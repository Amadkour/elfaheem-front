// The hubs' parsers (lib/features/hubs/) against the examples of the server's docs (test/fixtures/hubs/*.json: the
// ```json blocks of ../back/docs/hubs/api_*.md, in order) and the games answers of B1. Nothing here may throw on a
// missing or odd field, and no text of the Quran may change on the way.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart';
import 'package:flutter_education_app/features/hubs/admin_content.dart';
import 'package:flutter_education_app/features/hubs/games_hub.dart';
import 'package:flutter_education_app/features/hubs/hubs_json.dart';
import 'package:flutter_education_app/features/hubs/nahw_hub.dart';
import 'package:flutter_education_app/features/hubs/packages_hub.dart';
import 'package:flutter_education_app/features/hubs/private_religion.dart';
import 'package:flutter_education_app/features/hubs/question_report_api.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/reminders_hub.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// The [i]th example of a doc.
Map<String, dynamic> ex(String doc, int i) =>
    Map<String, dynamic>.from(((jsonDecode(File('test/fixtures/hubs/$doc.json').readAsStringSync()) as List)[i] as Map)['body'] as Map);

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('Quran', () {
    test('the surahs and a passage: the text as sent, one credit', () {
      final list = QuranSurahIndex.fromJson(ex('quran', 1));
      expect(list.totalAyat, 6236);
      expect(list.surahs.first.number, 1);
      expect(list.surahs.first.name.ar, isNotEmpty);
      final raw = ex('quran', 2);
      final p = QuranPassage.fromJson(raw);
      final first = (raw['ayat'] as List).first as Map;
      expect(p.ayat.first.text, first['text']);
      expect(p.ayat.first.words, first['words']);
      expect(p.ayat.first.ref, '${first['surah']}:${first['ayah']}');
      expect(QuranAttribution.from(ex('quran', 0))!.url, 'https://tanzil.net');
      expect(QuranPassage.fromJson(ex('quran', 3)).page, isNotNull);
    });

    test('hub, plan, today, a card', () {
      final raw = ex('quran', 4);
      expect(QuranHubState.fromJson(raw).enabled, raw['enabled']);
      expect(QuranHubState.fromJson(raw).reminderPerWeek, raw['reminder_per_week']);
      final plan = QuranMemoPlan.fromJson(ex('quran', 5));
      expect(plan.id, ex('quran', 5)['id']);
      expect(plan.ayatTotal, greaterThan(0));
      final today = QuranToday.fromJson(ex('quran', 6));
      expect(today.date, isNotNull);
      expect(today.dueTotal, (ex('quran', 6)['counts'] as Map)['due_total']);
      expect(QuranMemoCard.from(ex('quran', 8))!.learnedAt!.isUtc, isTrue);
    });

    test('the four kinds of question, and a result', () {
      final q = [for (final i in [9, 10, 11, 12]) QuranTestQuestion.fromJson(ex('quran', i))];
      expect([for (final x in q) x.kind], containsAll(kQuranTestKinds));
      for (final x in q) {
        expect(x.supported, isTrue, reason: x.kind);
      }
      final gap = q.firstWhere((x) => x.kind == 'missing_word');
      expect(gap.words[gap.index], isNull);
      expect(q.firstWhere((x) => x.kind == 'which_surah').surahOptions, isNotEmpty);
      final r = QuranTestResult.fromJson(ex('quran', 15));
      expect(r.total, ex('quran', 15)['total']);
      expect(r.results, isNotEmpty);
    });

    test('progress = the old shape plus the cards', () {
      final p = QuranHubProgress.fromJson(ex('quran', 16));
      expect(p.surahs.first.total, greaterThan(0));
      expect(p.cardsTotal, (ex('quran', 16)['cards'] as Map)['total']);
      expect(p.byBox.keys, everyElement(inInclusiveRange(1, 5)));
    });
  });

  test('a reminder, and today without one', () {
    final s = HubReminderState.fromJson(ex('content', 0));
    expect(s.state, 'ready');
    expect(s.reminder!.ayah!.ayat.length, 2);
    expect(s.reminder!.ayah!.ref, '94:5-6');
    expect(s.reminder!.hadith, isNull);
    expect(HubReminder.from(null), isNull);
    expect(HubReminderState.fromJson(const {}).state, 'off');
  });

  group('grammar', () {
    test('the path and a rule', () {
      final p = NahwPath.fromJson(ex('nahw', 0));
      expect(p.band, 'middle');
      expect(p.next!.ruleKey, 'muthanna');
      expect(p.review!.due, 2);
      final l = p.levels.single;
      expect((l.number, l.inBand, l.locked, l.test.available, l.percent), (3, true, false, true, 10));
      expect(l.rules.single.mastery.state, 'learning');
      expect(l.rules.single.lessons.single.id, 21);

      final r = NahwRule.fromJson(ex('nahw', 1));
      expect(r.extras.examples.map((e) => e.quran), [false, true]);
      expect(r.extras.examples.last.wordIndex, 0);
      expect(r.extras.mistakes.single.wrong, isNotEmpty);
      expect(r.extras.attribution!.url, 'https://tanzil.net');
      expect(r.nextKey, 'fil_azmina');
    });

    test('a lesson carries its examples, and keeps them when a stage is done', () {
      final l = NahwLesson.from({...ex('nahw', 1), 'id': 5}).withStages(1, const []);
      expect(l.extras.examples.length, 2);
      expect(NahwLesson.from(const {'id': 1}).extras.isEmpty, isTrue);
    });

    test('a drawn question has no answer, is answered by key, and is shown solved after', () {
      final d = NahwHubDraw.from(ex('nahw', 2))!;
      expect(d.questions.length, 2);
      final q = d.questions.first;
      expect((q.source, q.ref, q.toExercise().answer.isEmpty), ('nahw_exercise', '120', true));
      expect(q.answer(const NahwResponse(choice: 1)), {'key': 'nahw_exercise:120', 'index': 1});
      AppConfig.lang = 'en';
      expect(d.questions.last.toExercise().options, ['True', 'False']);
      final r = NahwHubResult.fromJson(ex('nahw', 3));
      expect(q.toExercise(expected: r.results.single.expected).answerIndex, 0);
      expect((r.levelPassed, r.nextLevel!.id, r.rules.single.after.state), (true, 4, 'weak'));
    });

    test('a review', () {
      expect(NahwReview.fromJson(ex('nahw', 4)).count.due, 2);
      expect(NahwReview.fromJson(const {'due': 0}).session, isNull);
    });
  });

  group('packages', () {
    test('a learner reads `full` and `seats_left`, never the taken seats', () {
      final p = TeacherPackage.fromJson(ex('packages', 1));
      expect(p.hub.seatsLeft, 5);
      expect(p.isFull, isFalse);
      expect(p.hub.area!.name.text, 'مدينة نصر');
      expect((p.hub.showPhone, p.hub.arrangeWithStudent, p.hub.holdPolicy), (true, true, null));
      final full = TeacherPackage.fromJson({...ex('packages', 1), 'full': true, 'seats_left': 0});
      expect((full.isFull, full.isClosedFull), (true, true));
      // an older server: the counts as before
      expect(TeacherPackage.fromJson(const {'id': 1, 'max_students': 2, 'seats_taken': 2}).isFull, isTrue);
    });

    test('contact, teacher card, refunds, body', () {
      final c = PackageContact.fromJson(ex('packages', 4));
      expect((c.canChat, c.conversationId, c.phone), (true, 31, '+201000000001'));
      expect(teacherFromPrice(ex('packages', 3)).price, 30);
      final r = PackageRefundRow.fromJson(hubMaps(ex('packages', 6)['items']).single);
      expect((r.reason, r.packageTitle, r.studentName, r.seatFree), ('full', 'حفظ جزء عم', 'ph_s1', false));
      expect(packageHubBody(showPhone: true), {'show_phone': true});
      expect(packageHubBody(clearArea: true), {'area_id': null});
    });
  });

  group('the private choice', () {
    test('consent and choice', () {
      final c = ReligionConsent.fromJson(ex('private', 0));
      expect(c.version, 'EG-2026-12-draft1');
      expect(c.values.length, 4);
      expect(c.labels['other'], isNotNull);
      final v = ReligionChoice.fromJson(ex('private', 1));
      expect((v.asked, v.consentGiven == v.consentVersion), (true, true));
      expect(ReligionChoice.fromJson(const {}).value, isNull);
      expect(religionSignUpFields(null, c), isEmpty);
      expect(religionSignUpFields('other', null), isEmpty);
      expect(religionSignUpFields('other', c)['religion_consent_version'], c.version);
    });

    test('never in the debug log, never in a cache', () {
      expect(redactForLog({'religion': 'x', 'religion_consent_version': 'y'}), {'religion': '***', 'religion_consent_version': '***'});
      expect(isPrivateLogPath('/api/v1/me/private/religion'), isTrue);
      expect(isPrivateLogPath('/api/v1/me/home'), isFalse);
      final code = File('lib/features/hubs/private_religion.dart').readAsLinesSync().where((l) => !l.trimLeft().startsWith('//')).join('\n');
      for (final word in ['readThrough', 'ReadCache', 'Outbox', 'SharedPreferences', 'StorageService', 'debugPrint', 'log(']) {
        expect(code.contains(word), isFalse, reason: word);
      }
    });
  });

  test('reported questions', () {
    final h = QuestionHide.fromJson(ex('reports', 1));
    expect(h.refs, ['812', '813']);
    expect(h.hidden, isTrue);
    final l = ReportedQuestions.fromJson(ex('reports', 2));
    final q = l.page.items.single;
    expect((q.id, q.status, q.share, q.editable, l.counts['open'], l.sharePercent), (41, 'waiting', 54.5, true, 2, 30));
    expect(q.reasons['wrong_answer'], 3);
  });

  test('the content manager: an import, the history, the switches', () {
    final i = ContentImport.fromJson(ex('content', 1));
    expect((i.rows, i.ok, i.errors.single.why), (6, 2, 'duplicate'));
    final h = HubPage.of(ex('content', 2), ContentRevision.fromJson);
    expect((h.items.single.table, h.items.single.rowId, h.items.single.revertible), ('reminders', '12', true));
    expect(h.items.single.changes['note']!.before, isNull);
    final s = HubSwitchGroup.listFrom(const {
      'hubs': [
        {
          'key': 'quran', 'title_ar': 'القرآن', 'title_en': 'Quran', 'on': true,
          'switches': [{'key': 'quran.reminders', 'on': false, 'partial': true}],
        },
      ],
    });
    expect((s.single.switches.single.on, s.single.switches.single.partial), (false, true));
  });

  test('games: hubs, a mix, a ladder, a play', () {
    final h = GameHubs.fromJson(const {
      'hubs': [
        {
          'key': 'quran', 'name_ar': 'القرآن', 'name_en': 'Quran', 'subject_ids': [4], 'templates': ['verse_builder'],
          'skill': {'hub': 'quran', 'rating': 2.5, 'level': 'medium', 'streak': 1, 'rounds': 3},
          'levels': [{'key': 'easy', 'total': 20, 'unseen': 4}], 'mine': null,
        },
      ],
      'levels': [{'key': 'easy', 'name_ar': 'سهل', 'name_en': 'Easy', 'difficulty': [1, 2]}],
      'adaptive': true, 'ladder': {'up_after': 3, 'down_after': 2}, 'rounds': {'min': 1, 'max': 8, 'default': 5},
    });
    expect((h.hub('quran')!.needsSwitch, h.hub('quran')!.counts['easy']!.unseen, h.level('easy')!.to), (true, 4, 2));
    final mix = GameHubMix.fromJson(const {
      'mix_id': 'm', 'hub': 'culture', 'level': 'easy',
      'rounds': [
        {
          'round': 1, 'game_id': 7, 'draw_id': 'd', 'template': 'jump_runner', 'upgrades': {'gun': 2}, 'items': [],
          'ladder': {'centre': 'easy', 'count': 5, 'steps': [{'level': 'easy', 'positions': [0, 1]}]},
        },
      ],
    });
    final d = mix.rounds.single;
    expect((d.gameId, d.mixRound, d.ladder!.upAfter, d.upgrades['gun']), (7, 1, 3, 2));
    expect(const V4Draw({'ladder': null}).ladder, isNull);
    final p = V4PlayResult.fromJson(const {
      'skill': {'hub': 'nahw', 'rating': 3.4, 'was': 3.1, 'level': 'hard', 'level_was': 'medium'},
      'upgrades_unlocked': [{'template': 'rocket_shooter', 'key': 'gun', 'level': 2, 'max': 3, 'next_run': 8}],
      'upgrades': {'gun': 2},
    });
    expect((p.skill!.levelUp, p.upgradesUnlocked.single.nextRun, p.upgrades['gun']), (true, 8, 2));
  });

  test('odd answers never throw', () {
    for (final bad in <Object?>[null, 'x', 3, const [], const {'items': 'x', 'levels': 3, 'hubs': null, 'ayat': {}, 'rules': 'x'}]) {
      GameHubs.fromJson(bad);
      GameHubMix.fromJson(bad);
      QuranPassage.fromJson(bad);
      QuranToday.fromJson(bad);
      QuranTestResult.fromJson(bad);
      QuranHubProgress.fromJson(bad);
      HubReminderState.fromJson(bad);
      NahwPath.fromJson(bad);
      NahwReview.fromJson(bad);
      NahwHubResult.fromJson(bad);
      PackageContact.fromJson(bad);
      ReligionConsent.fromJson(bad);
      ReportedQuestions.fromJson(bad);
      ContentImport.fromJson(bad);
      ContentRevision.fromJson(bad);
    }
  });

  test('every new server code has a text in both languages; a parent\'s consent keeps its own', () {
    const codes = [
      'hub_unknown', 'level_unknown', 'rounds_out_of_range', 'no_items', 'hub_level', 'quran_hub_off', 'quran_text_not_loaded',
      'reciter_unknown', 'quran_surah_not_found', 'quran_page_not_found', 'quran_juz_not_found', 'quran_bad_range', 'quran_bad_ref',
      'quran_bad_value', 'quran_bad_surah', 'quran_plan_exists', 'quran_plan_limit', 'quran_plan_done', 'quran_plan_not_found',
      'quran_no_questions', 'quran_bad_token', 'quran_test_expired', 'quran_bad_answer', 'nahw_bad_band', 'nahw_rule_not_found',
      'nahw_level_locked', 'nahw_level_not_found', 'nahw_lesson_not_found', 'nahw_exercise_not_found', 'nahw_no_questions',
      'nahw_bad_token', 'nahw_draw_expired', 'nahw_draw_changed', 'nahw_bad_lesson', 'nahw_bad_kind', 'nahw_key_taken',
      'nahw_bad_answers', 'nahw_bad_exercise', 'reminder_not_found', 'note_not_found', 'content_bad_value', 'content_conflict',
      'bad_import_file', 'revision_not_found', 'revision_not_revertible', 'revision_nothing_to_do', 'revision_conflict',
      'hub_switch_unknown', 'admin_only', 'permission_denied', 'super_admin_only', 'report_reason_required', 'report_bad_value',
      'question_not_found', 'too_many_reports', 'report_not_found', 'question_not_editable', 'value_invalid', 'consent_required',
      'consent_outdated', 'guardian_account', 'private_field', 'enrol_first', 'booking_only', 'group_full', 'students_only',
      'not_pending', 'quran_gender_rule', 'package_full', 'feature_disabled',
    ];
    for (final c in codes) {
      String text(String lang) {
        AppConfig.lang = lang;
        return apiErrorText(ApiException(statusCode: 422, message: 'RAW', code: c, body: {'detail': {'code': c}}));
      }

      expect(text('ar'), isNot('RAW'), reason: c);
      expect(RegExp('[A-Za-z]').hasMatch(text('en')), isTrue, reason: c);
    }
    AppConfig.lang = 'en';
    String consent(Map<String, dynamic> d) => apiErrorText(
        ApiException(statusCode: 422, message: 'RAW', code: 'consent_required', body: {'detail': {'code': 'consent_required', ...d}}));
    expect(consent(const {}), contains('parent'));
    expect(consent(const {'consent_version': 'v'}), isNot(contains('parent')));
  });
}
