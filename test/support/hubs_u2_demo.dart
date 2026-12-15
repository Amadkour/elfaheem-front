// Hubs U2: the hubs' answers for tests and renders (shapes of ../back docs/hubs/api_games.md), the strings not folded yet, and
// a signed-in student for "hide this question".
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:provider/provider.dart';

import 'fake_api.dart';

void loadU2Strings() {
  translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  final f = File('docs/hubs/strings/new_u2.json');
  if (f.existsSync()) translation.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
}

/// A student over [child] (the provider must be above the Navigator: the sheets read it).
Future<Widget Function(Widget)> asStudent() async {
  final storage = await StorageService.getInstance();
  await storage.saveUser({'id': 5, 'name': 'سارة', 'gmail': 's@example.test', 'role': 'student'});
  final auth = MyAuthProvider(storage: storage)..loadCachedUser();
  return (child) => ChangeNotifierProvider<MyAuthProvider>.value(value: auth, child: child);
}

const _levels = [
  {'key': 'easy', 'name_ar': 'سهل', 'name_en': 'Easy', 'difficulty': [1, 2]},
  {'key': 'medium', 'name_ar': 'متوسط', 'name_en': 'Medium', 'difficulty': [3, 3]},
  {'key': 'hard', 'name_ar': 'صعب', 'name_en': 'Hard', 'difficulty': [4, 4]},
  {'key': 'expert', 'name_ar': 'خبير', 'name_en': 'Expert', 'difficulty': [5, 5]},
];

Map<String, dynamic> hubsJson({bool quranOn = false, bool adaptive = true, bool empty = false}) {
  Map<String, dynamic> hub(String key, String ar, String en, String level, List<(int, int)> counts) => {
        'key': key, 'name_ar': ar, 'name_en': en, 'subject_ids': [1], 'templates': ['challenge_quiz', 'rocket_shooter'], //
        'skill': adaptive ? {'hub': key, 'rating': 3.0, 'level': level, 'streak': 1, 'rounds': 4} : null,
        'levels': [
          for (final (i, l) in _levels.indexed) {'key': l['key'], 'total': empty ? 0 : counts[i].$1, 'unseen': empty ? 0 : counts[i].$2},
        ],
      };
  return {
    'hubs': [
      hub('culture', 'الثقافة العامة', 'General knowledge', 'medium', [(120, 80), (90, 76), (40, 40), (0, 0)]),
      hub('nahw', 'النحو', 'Arabic grammar', 'easy', [(60, 60), (44, 44), (20, 20), (12, 12)]),
      {...hub('quran', 'القرآن الكريم', 'The Quran', 'easy', [(80, 80), (30, 30), (0, 0), (0, 0)]), 'mine': quranOn},
    ],
    'levels': _levels, 'adaptive': adaptive, 'ladder': {'up_after': 3, 'down_after': 2}, //
    'rounds': {'min': 1, 'max': 8, 'default': 5}, 'stage_band': 'primary', 'country': 'EG',
  };
}

Map<String, dynamic> mcqJson(int n, {int? id}) => {
      'n': n, 'id': id ?? 100 + n, 'rev': 1, 'type': 'mcq', 'max': 1, //
      'prompt': {'ar': 'ما عاصمة مصر؟ ($n)', 'en': 'What is the capital of Egypt? ($n)'},
      'body': {'options': [{'text': 'القاهرة'}, {'text': 'الرياض'}, {'text': 'تونس'}], 'answer': 0, 'show': [0, 1, 2]},
    };

/// A round of [template]; the ids start at [from]. [ladder]: 4 easy, 4 medium (the centre), 4 hard questions, [count] played.
Map<String, dynamic> drawJson(String template, {int game = 2, int from = 100, int n = 6, bool ladder = false, int count = 4, int round = 0}) => {
      'draw_id': 'd$game', 'game_id': game, 'template': template, 'kind': 'round', 'seed': 7, 'sacred': false, 'round': round, //
      'settings': {'timer_s': 0, 'lives': 0, 'count': ladder ? count : n, 'music': false, 'penalty': 'soft'},
      'items': [for (var i = 0; i < (ladder ? 12 : n); i++) mcqJson(i, id: from + i)],
      'max_score': ladder ? count : n, 'round_id': null, 'hub': 'culture', 'level': 'medium', 'upgrades': {'gun': 1},
      'ladder': !ladder
          ? null
          : {
              'centre': 'medium', 'count': count, 'up_after': 3, 'down_after': 2, //
              'steps': [
                {'level': 'easy', 'positions': [4, 5, 6, 7]},
                {'level': 'medium', 'positions': [0, 1, 2, 3]},
                {'level': 'hard', 'positions': [8, 9, 10, 11]},
              ],
            },
    };

Map<String, dynamic> mixJson(List<Map<String, dynamic>> rounds) => {'mix_id': 'm1', 'hub': 'culture', 'level': 'medium', 'seed': 1, 'rounds': rounds};

/// The answer to a play.
Map<String, dynamic> playJson({int score = 5, int max = 6, int coins = 4, bool up = false, List<int> excluded = const []}) => {
      'play': {'id': 1, 'score': score, 'max_score': max, 'stars': 2, 'duration_s': 20},
      'stars': 2, 'score': score, 'max_score': max, 'coins_awarded': coins, 'excluded_ids': excluded, //
      'skill': {'hub': 'culture', 'rating': up ? 3.6 : 3.1, 'level': up ? 'hard' : 'medium', 'was': 3.0, 'level_was': 'medium'},
    };

/// The body of a recorded request is in `RequestOptions.data`: handlers push it here.
Map<String, dynamic> bodyOf(dynamic o) => Map<String, dynamic>.from(o.data is String ? jsonDecode(o.data as String) as Map : o.data as Map);

FakeApi hubsFake(Map<String, FakeHandler> routes) => FakeApi(routes, latency: Duration.zero);
