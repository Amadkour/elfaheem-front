// The grammatical roles under the words (nahw_roles.dart) and the pure helpers of the exercise view: a label is only
// ever what the lesson's own text says about a QUOTED word. A role put under the wrong word teaches the child a wrong
// i'rab, so the rule is: when in doubt, no label.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show AppAccent;
import 'package:flutter_education_app/features/learn_kit/learn_kit.dart' show LearnMark;
import 'package:flutter_education_app/features/nahw/nahw_exercise_view.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/nahw/nahw_roles.dart';
import 'package:flutter_test/flutter_test.dart';

NahwExercise _choose(String prompt, List<String> options, int answer, {String explanation = '', String? en}) => NahwExercise.from({
      'id': 5,
      'kind': 'choose',
      'prompt': prompt,
      'data': {'options': options, 'prompt_en': ?en},
      'answer': {'index': answer},
      'explanation': explanation,
    });

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('nahwRoleAt', () {
    test('the role at the start of the text, as the text writes it (with its harakat)', () {
      expect(nahwRoleAt('فاعل مرفوع وعلامة رفعه الضمة'), 'فاعل');
      expect(nahwRoleAt('فَاعِلٌ مَرْفُوعٌ'), 'فَاعِلٌ');
      expect(nahwRoleAt('مفعول به منصوب'), 'مفعول به');
      expect(nahwRoleAt('اسم مجرور بالباء'), 'اسم مجرور');
      expect(nahwRoleAt('مبتدأ مرفوع'), 'مبتدأ');
      expect(nahwRoleAt('حرف جر'), 'حرف جر');
    });

    test('the longest name wins: a deputy doer is not a doer, a past verb is not just a verb', () {
      expect(nahwRoleAt('نائب فاعل مرفوع'), 'نائب فاعل');
      expect(nahwRoleAt('فِعْلٌ مَاضٍ مبني على الفتح'), 'فِعْلٌ مَاضٍ');
      expect(nahwRoleAt('فعل مضارع مرفوع'), 'فعل مضارع');
      expect(nahwRoleAt('مضاف إليه مجرور'), 'مضاف إليه');
      expect(nahwRoleAt('مضاف'), 'مضاف');
      expect(nahwRoleAt('بدل بعض من كل'), 'بدل بعض من كل');
    });

    test('the noun and the predicate of kana and inna carry their owner', () {
      expect(nahwRoleAt('اسم كان مرفوع'), 'اسم كان');
      expect(nahwRoleAt('خبر إنّ مرفوع'), 'خبر إنّ');
      expect(nahwRoleAt('اسم «كان» مرفوع'), 'اسم كان');
      expect(nahwRoleAt('خبر مرفوع'), 'خبر');
      expect(nahwRoleAt('اسم جميل'), 'اسم');
    });

    test('a text that names no role gives no label', () {
      for (final s in ['', '   ', 'كلمة جميلة', 'مرفوع بالضمة', 'the subject', '؟', ': فاعل']) {
        expect(nahwRoleAt(s), isNull, reason: '"$s"');
      }
    });

    test('the role stops at the punctuation', () {
      expect(nahwRoleAt('فاعل، وهو مرفوع'), 'فاعل');
      expect(nahwRoleAt('فاعل.'), 'فاعل');
      expect(nahwRoleAt('مفعول: به'), isNull, reason: 'the name is cut at the colon, and "مفعول" alone is no role');
    });
  });

  group('nahwNoteRoles', () {
    final words = ['كَتَبَ', 'الطَّالِبُ', 'الدَّرْسَ', 'بِالقَلَمِ'];

    test('each quoted word of the sentence gets the role the note gives it', () {
      const note = '«كَتَبَ» فعل ماض، و«الطَّالِبُ» فاعل مرفوع، و«الدَّرْسَ»: مفعول به منصوب.';
      expect(nahwNoteRoles(words, note), {0: 'فعل ماض', 1: 'فاعل', 2: 'مفعول به'});
    });

    test('a word quoted without its harakat, or with a joined letter in the sentence, is still found', () {
      expect(nahwNoteRoles(words, '«الطالب» فاعل'), {1: 'فاعل'});
      expect(nahwNoteRoles(words, '«القَلَمِ» اسم مجرور بالباء'), {3: 'اسم مجرور'});
    });

    test('no label when in doubt: a word that is not there, is there twice, a quote of two words, a note that names no role', () {
      expect(nahwNoteRoles(words, '«المعلم» فاعل'), isEmpty);
      expect(nahwNoteRoles(['جاء', 'الولد', 'ثم', 'الولد'], '«الولد» فاعل'), isEmpty, reason: 'which of the two?');
      expect(nahwNoteRoles(words, '«كتب الطالب» جملة فعلية'), isEmpty);
      expect(nahwNoteRoles(words, '«الطَّالِبُ» هو من قام بالفعل'), isEmpty);
      expect(nahwNoteRoles(words, 'الطالب فاعل'), isEmpty, reason: 'not quoted');
      expect(nahwNoteRoles(words, ''), isEmpty);
      expect(nahwNoteRoles(const [], '«كتب» فعل'), isEmpty);
    });

    test('the first thing said about a word stays', () {
      expect(nahwNoteRoles(words, '«الطَّالِبُ» فاعل. وقيل «الطَّالِبُ» مبتدأ'), {1: 'فاعل'});
    });
  });

  group('nahwAskedRole', () {
    test('a question that asks for one role names it', () {
      expect(nahwAskedRole('أين الفاعل في الجملة: نجح الطالب؟'), 'الفاعل');
      expect(nahwAskedRole('أَيْنَ الفَاعِلُ فِي الجملة: نجح الطالب؟'), 'الفاعل', reason: 'the harakat of the question do not matter');
      expect(nahwAskedRole('ما المفعول به في: قرأ الولد الكتاب؟'), 'المفعول به');
      expect(nahwAskedRole('حدد المبتدأ في الجملة: العلم نور'), 'المبتدأ');
    });

    test('any other question names none', () {
      for (final s in ['أين الكتاب في الجملة: الكتاب مفيد؟', 'ما معنى الكاف في هذه الجملة؟', 'Which word is the subject?', '', 'الفاعل مرفوع دائماً']) {
        expect(nahwAskedRole(s), isNull, reason: '"$s"');
      }
    });
  });

  group('nahwSplitPrompt', () {
    test('the sentence on its own line, the asked word in quotes', () {
      final s = nahwSplitPrompt('ما إعراب الكلمة التي بين القوسين؟\nظَهَرَ «الهِلَالَانِ» فِي السَّمَاءِ')!;
      expect(s.question, 'ما إعراب الكلمة التي بين القوسين؟');
      expect(s.words, ['ظَهَرَ', 'الهِلَالَانِ', 'فِي', 'السَّمَاءِ'], reason: 'the quotes are not part of the word, every mark stays');
      expect(s.target, 1);
    });

    test('the sentence quoted at the end, the asked word named in the question', () {
      final s = nahwSplitPrompt('ما الإعراب الصحيح لكلمة «يَسْمَعَا» في الجملة: «الطالبان لم يَسْمَعَا الدرس»؟')!;
      expect(s.words, ['الطالبان', 'لم', 'يَسْمَعَا', 'الدرس']);
      expect(s.target, 2);
      expect(s.question.endsWith(':'), isTrue);
    });

    test('a sentence with no asked word has no target', () {
      final s = nahwSplitPrompt('ما معنى الكاف في هذه الجملة؟\nالعِلْمُ كَالنُّورِ')!;
      expect(s.words, ['العِلْمُ', 'كَالنُّورِ']);
      expect(s.target, -1);
    });

    test('only a question: nothing to split', () {
      for (final s in ['أيّ الكلمات الآتية فعل؟', '', 'Which word is a verb?\nfirst second third', 'ما نوع الكلمة؟\nكتاب', 'اختر: الصواب']) {
        expect(nahwSplitPrompt(s), isNull, reason: '"$s"');
      }
    });
  });

  group('the helpers of the exercise view', () {
    test('nahwSplitTarget: the word is found whatever its harakat, and the sentence keeps its own form of it', () {
      expect(nahwSplitTarget('هَبَطَ العُصْفُورُ عَلَى الشجرة', 'الشجرة', const []), ('هَبَطَ العُصْفُورُ عَلَى', 'الشجرة', ''));
      expect(nahwSplitTarget('نجح الطَّالِبُ في الامتحان', 'الطالب', const []), ('نجح', 'الطَّالِبُ', 'في الامتحان'));
      expect(nahwSplitTarget('الطالب نجح', 'الطالب', const []), ('', 'الطالب', 'نجح'));
    });

    test('nahwSplitTarget: no word told, the options name it; not in the sentence, the sentence is whole', () {
      expect(nahwSplitTarget('نجح الطالب', '', ['الطالبُ', 'الطالبَ']), ('نجح', 'الطالب', ''));
      expect(nahwSplitTarget('نجح الطالب', 'المعلم', const []), ('نجح الطالب', '', ''));
      expect(nahwSplitTarget('نجح الطالب', '', const []), ('نجح الطالب', '', ''));
      expect(nahwSplitTarget('', 'الطالب', const []), ('', '', ''));
    });

    test('nahwWordChoice: a question whose options ARE its sentence is asked on the sentence itself', () {
      expect(nahwWordChoice(_choose('أين الفاعل في الجملة: نَجَحَ الطَّالِبُ؟', ['نَجَحَ', 'الطَّالِبُ'], 1)), 'أين الفاعل في الجملة؟');
      // the options without the harakat of the question are the same sentence
      expect(nahwWordChoice(_choose('أين الفاعل في الجملة: نَجَحَ الطَّالِبُ؟', ['نجح', 'الطالب'], 1)), isNotNull);
      AppConfig.lang = 'en';
      expect(nahwWordChoice(_choose('أين الفاعل في الجملة: نجح الطالب؟', ['نجح', 'الطالب'], 1, en: 'Where is the subject: نجح الطالب?')), 'Where is the subject?');
    });

    test('nahwWordChoice: any other question keeps its options as a list', () {
      expect(nahwWordChoice(_choose('أيّ الكلمات الآتية فعل؟', ['قلم', 'جلس'], 1)), isNull, reason: 'no sentence in the question');
      expect(nahwWordChoice(_choose('أين الفاعل في الجملة: نجح الطالب؟', ['الطالب', 'نجح'], 0)), isNull, reason: 'not in the order of the sentence');
      expect(nahwWordChoice(_choose('أين الفاعل في الجملة: نجح الطالب المجتهد؟', ['نجح', 'الطالب'], 1)), isNull, reason: 'a word is missing');
      expect(nahwWordChoice(NahwExercise.from({'id': 1, 'kind': 'fill', 'prompt': 'أكمل: نجح الطالب', 'data': {'options': ['نجح', 'الطالب']}, 'answer': {'text': 'نجح'}})), isNull);
    });

    test('the marks of a list: nothing is told before the check; after it the right one always shows', () {
      expect(nahwPickMarks(3, null, 1, false), [LearnMark.idle, LearnMark.idle, LearnMark.idle]);
      expect(nahwPickMarks(3, 2, 1, false), [LearnMark.idle, LearnMark.idle, LearnMark.selected], reason: 'the right one is not given away');
      expect(nahwPickMarks(3, 1, 1, true), [LearnMark.idle, LearnMark.correct, LearnMark.idle]);
      expect(nahwPickMarks(3, 2, 1, true), [LearnMark.idle, LearnMark.missed, LearnMark.wrong]);
      expect(nahwPickMarks(3, null, 1, true), [LearnMark.idle, LearnMark.missed, LearnMark.idle]);
      expect(nahwPickMarks(0, null, 0, true), isEmpty);
    });

    test('a checked word board: the asked role on the right word, "not it" on a wrong pick', () {
      final e = _choose('أين الفاعل في الجملة: نَجَحَ الطَّالِبُ؟', ['نَجَحَ', 'الطَّالِبُ'], 1, explanation: '«نَجَحَ» فعل ماض.');
      expect(nahwCheckedRoles(e, 1), {0: 'فعل ماض', 1: 'الفاعل'});
      expect(nahwCheckedRoles(e, 0), {0: 'ليس الفاعل', 1: 'الفاعل'});
      expect(nahwCheckedRoles(e, null), {0: 'فعل ماض', 1: 'الفاعل'});
      // a question that asks for no role adds none of its own
      expect(nahwCheckedRoles(_choose('أيّ الكلمات فعل؟', ['قلم', 'جلس'], 1), 0), isEmpty);
    });

    test('a role has its colour; an unknown one still gets a colour', () {
      expect(nahwRoleAccent('فعل ماض'), AppAccent.sky);
      expect(nahwRoleAccent('فَاعِلٌ'), AppAccent.lime);
      expect(nahwRoleAccent('مبتدأ'), AppAccent.lime);
      expect(nahwRoleAccent('مفعول به'), AppAccent.sun);
      expect(nahwRoleAccent('خبر'), AppAccent.sun);
      expect(nahwRoleAccent('اسم مجرور'), AppAccent.grape);
      expect(nahwRoleAccent('مضاف إليه'), AppAccent.grape);
      expect(nahwRoleAccent('حال'), AppAccent.mint);
      expect(nahwRoleAccent(''), AppAccent.mint);
    });
  });
}
