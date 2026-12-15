// lib/features/hubs/quran_hub.dart — the Quran hub: the reader, the hub switch, plans, today, tests and progress.
// Server: B2, payloads in ../back/docs/hubs/api_quran.md. Reminders and notes: reminders_hub.dart.
//
//   GET  /api/v1/quran/surahs · /quran/surahs/{n}/ayat?from&to · /quran/pages/{p} · /quran/juz/{n}   (no sign-in)
//   GET | PUT /api/v1/me/quran/hub                          the student's own switch, reminders, daily goal
//   GET | POST /api/v1/me/quran/plans · PUT | DELETE …/{id}
//   GET  /api/v1/me/quran/today · POST …/today/learned      new ayat per plan and the cards due
//   POST /api/v1/me/quran/tests/draw · …/tests/submit       graded on the server
//   GET  /api/v1/me/quran/progress                          (and the teacher's / parent's route: the same shape)
//
// THE TEXT IS SHOWN EXACTLY AS SENT: never trim, normalise, re-join or shorten [QuranAyah.text] / `words`. A hidden
// word is one item of `words` drawn as a gap. `basmala: true` = draw the answer's `basmala` above that ayah. Every
// screen with text shows the source with a link ([QuranSourceLine], sources_page.dart).
//
// Offline: the text, today, plans and progress are kept in ReadCache. The hub switch is NOT kept anywhere: it may have
// been set by the private religion choice. Kill switches: `student_tab_quran` (all), `quran.memorize` (plans, today,
// tests). 403 `quran_hub_off` = the student's own switch.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart' show RecitationSegment;
import 'package:flutter_education_app/features/quran/quran_models.dart' show QuranProgress;

import 'hubs_json.dart';

const String kQuranMemorizeFeature = 'quran.memorize';
bool quranMemorizeOff() => AppConfig.disableList.contains(kQuranMemorizeFeature);

// ── the text ─────────────────────────────────────────────────────────────────

/// Where a text comes from (the Quran: Tanzil.net). The short form has no credit line.
class QuranAttribution {
  const QuranAttribution({this.text = '', this.url = '', this.version = '', this.licence = '', this.credit = ''});

  static QuranAttribution? from(Object? v) {
    if (v is! Map) return null;
    final m = hubMap(v);
    return QuranAttribution(
      text: hubStr(m['text']),
      url: hubStr(m['url']),
      version: hubStr(m['version']),
      licence: hubStr(m['licence']),
      credit: hubStr(m['credit']),
    );
  }

  final String text, url, version, licence, credit;
}

class QuranSurahInfo {
  const QuranSurahInfo({
    required this.number,
    required this.name,
    this.ayat = 0,
    this.revelation = '',
    this.juzFrom = 1,
    this.pageFrom = 1,
    this.revelationOrder,
  });

  factory QuranSurahInfo.fromJson(Map<String, dynamic> m) => QuranSurahInfo(
        number: hubInt(m['number']),
        name: HubText.fields(m, 'name'),
        ayat: hubInt(m['ayat']),
        revelation: hubStr(m['revelation']),
        juzFrom: hubInt(m['juz_from'], 1),
        pageFrom: hubInt(m['page_from'], 1),
        revelationOrder: hubIntN(m['revelation_order']),
      );

  final int number, ayat, juzFrom, pageFrom;
  final HubText name;

  /// `meccan` | `medinan`.
  final String revelation;
  final int? revelationOrder;
}

/// `GET /quran/surahs`.
class QuranSurahIndex {
  const QuranSurahIndex({this.surahs = const [], this.totalAyat = 6236, this.pages = 604, this.juz = 30, this.attribution, this.checksum = ''});

  factory QuranSurahIndex.fromJson(Object? v) {
    final m = hubMap(v);
    return QuranSurahIndex(
      surahs: [for (final s in hubMaps(m['surahs'])) QuranSurahInfo.fromJson(s)],
      totalAyat: hubInt(m['total_ayat'], 6236),
      pages: hubInt(m['pages'], 604),
      juz: hubInt(m['juz'], 30),
      attribution: QuranAttribution.from(m['attribution']),
      checksum: hubStr(m['checksum']),
    );
  }

  final List<QuranSurahInfo> surahs;
  final int totalAyat, pages, juz;
  final QuranAttribution? attribution;
  final String checksum;

  QuranSurahInfo? surah(int n) => surahs.where((s) => s.number == n).firstOrNull;
}

class QuranAyah {
  const QuranAyah({
    required this.surah,
    required this.ayah,
    required this.text,
    this.words = const [],
    this.juz,
    this.page,
    this.hizbQuarter,
    this.sajda,
    this.checksum = '',
    this.basmala = false,
    this.audio,
    this.card,
  });

  factory QuranAyah.fromJson(Map<String, dynamic> m) {
    final s = hubInt(m['surah']), a = hubInt(m['ayah']);
    final audio = hubMap(m['audio']);
    return QuranAyah(
      surah: s,
      ayah: a,
      text: hubStr(m['text']),
      words: hubStrs(m['words']),
      juz: hubIntN(m['juz']),
      page: hubIntN(m['page']),
      hizbQuarter: hubIntN(m['hizb_quarter']),
      sajda: hubStrN(m['sajda']),
      checksum: hubStr(m['checksum']),
      basmala: m['basmala'] == true,
      // read field by field: an odd number or name in the audio never costs the ayah its text
      audio: audio['url'] is String
          ? RecitationSegment(
              url: audio['url'] as String,
              startMs: hubInt(audio['start_ms']),
              endMs: hubIntN(audio['end_ms']),
              reciter: audio['reciter'] is String ? audio['reciter'] as String : null,
              ref: '$s:$a')
          : null,
      card: QuranMemoCard.from(m['card']),
    );
  }

  final int surah, ayah;

  /// Exactly as stored; `words.join(' ') == text`.
  final String text;
  final List<String> words;
  final int? juz, page, hizbQuarter;

  /// `recommended` | `obligatory` | null.
  final String? sajda;
  final String checksum;

  /// This ayah opens a surah: draw the answer's basmala above it.
  final bool basmala;

  /// For `GameAudio.instance.playRecitation([…])`; null when no `reciter` was asked for.
  final RecitationSegment? audio;

  /// Only in [QuranToday.due].
  final QuranMemoCard? card;

  String get ref => '$surah:$ayah';
}

/// A surah, a range of it, a page or a juz.
class QuranPassage {
  const QuranPassage({
    this.surah,
    this.from,
    this.to,
    this.page,
    this.juz,
    this.ayat = const [],
    this.surahs = const [],
    this.basmala = '',
    this.reciter,
    this.attribution,
    this.checksum = '',
  });

  factory QuranPassage.fromJson(Object? v) {
    final m = hubMap(v), rec = hubMap(m['reciter']);
    return QuranPassage(
      surah: m['surah'] is Map ? QuranSurahInfo.fromJson(hubMap(m['surah'])) : null,
      from: hubIntN(m['from']),
      to: hubIntN(m['to']),
      page: hubIntN(m['page']),
      juz: hubIntN(m['juz']),
      ayat: [for (final a in hubMaps(m['ayat'])) QuranAyah.fromJson(a)],
      surahs: [for (final s in hubMaps(m['surahs'])) QuranSurahInfo.fromJson(s)],
      basmala: hubStr(m['basmala']),
      reciter: rec.isEmpty ? null : (key: hubStr(rec['key']), name: HubText.fields(rec, 'name')),
      attribution: QuranAttribution.from(m['attribution']),
      checksum: hubStr(m['checksum']),
    );
  }

  /// The surah asked for (null for a page or a juz: see [surahs]).
  final QuranSurahInfo? surah;
  final int? from, to, page, juz;
  final List<QuranAyah> ayat;

  /// Every surah in the passage.
  final List<QuranSurahInfo> surahs;
  final String basmala;
  final ({String key, HubText name})? reciter;
  final QuranAttribution? attribution;
  final String checksum;
}

// ── the hub switch ───────────────────────────────────────────────────────────

class QuranHubState {
  const QuranHubState({
    this.enabled = false,
    this.chosen = false,
    this.reminderPerWeek = 7,
    this.reminderKinds = const ['ayah'],
    this.notify = false,
    this.dailyGoalAyat = 3,
    this.memorize = true,
    this.learn = true,
    this.reminders = true,
  });

  factory QuranHubState.fromJson(Object? v) {
    final m = hubMap(v), f = hubMap(m['features']);
    return QuranHubState(
      enabled: m['enabled'] == true,
      chosen: m['chosen'] == true,
      reminderPerWeek: hubInt(m['reminder_per_week'], 7),
      reminderKinds: hubStrs(m['reminder_kinds']),
      notify: m['notify'] == true,
      dailyGoalAyat: hubInt(m['daily_goal_ayat'], 3),
      memorize: f['memorize'] != false,
      learn: f['learn'] != false,
      reminders: f['reminders'] != false,
    );
  }

  final bool enabled;

  /// False = the switch was never set: offer it.
  final bool chosen;

  /// 0 = none.
  final int reminderPerWeek;

  /// `ayah` | `hadith`.
  final List<String> reminderKinds;
  final bool notify;
  final int dailyGoalAyat;

  /// The platform's kill switches.
  final bool memorize, learn, reminders;
}

// ── plans, cards, today ──────────────────────────────────────────────────────

class QuranMemoPlan {
  const QuranMemoPlan({
    required this.id,
    this.scope = 'surah',
    this.fromNo = 1,
    this.toNo = 1,
    this.dailyGoal = 3,
    this.state = 'active',
    this.startedAt,
    this.finishedAt,
    this.ayatTotal = 0,
    this.ayatLearned = 0,
    this.percent = 0,
    this.next,
    this.daysLeft,
    this.createdAt,
  });

  factory QuranMemoPlan.fromJson(Object? v) {
    final m = hubMap(v), n = hubMap(m['next']);
    return QuranMemoPlan(
      id: hubInt(m['id']),
      scope: hubStr(m['scope']),
      fromNo: hubInt(m['from_no'], 1),
      toNo: hubInt(m['to_no'], hubInt(m['from_no'], 1)),
      dailyGoal: hubInt(m['daily_goal'], 3),
      state: hubStrN(m['state']) ?? 'active',
      startedAt: hubUtc(m['started_at']),
      finishedAt: hubUtc(m['finished_at']),
      ayatTotal: hubInt(m['ayat_total']),
      ayatLearned: hubInt(m['ayat_learned']),
      percent: hubDbl(m['percent']),
      next: n.isEmpty ? null : (surah: hubInt(n['surah']), ayah: hubInt(n['ayah'])),
      daysLeft: hubIntN(m['days_left']),
      createdAt: hubUtc(m['created_at']),
    );
  }

  static List<QuranMemoPlan> listFrom(Object? v) => [for (final m in hubMaps(v)) QuranMemoPlan.fromJson(m)];

  final int id, fromNo, toNo, dailyGoal, ayatTotal, ayatLearned;

  /// `surah` | `pages` | `juz`.
  final String scope;

  /// `active` | `paused` | `done` | `archived`.
  final String state;
  final DateTime? startedAt, finishedAt, createdAt;

  /// 0–100.
  final double percent;
  final ({int surah, int ayah})? next;
  final int? daysLeft;
}

/// An ayah's review card (boxes 1–5: due after 1 / 3 / 7 / 14 / 30 days).
class QuranMemoCard {
  const QuranMemoCard({
    required this.surah,
    required this.ayah,
    this.box = 1,
    this.dueAt,
    this.untested = false,
    this.lapses = 0,
    this.reviews = 0,
    this.lastKind,
    this.lastAt,
    this.learnedAt,
    this.moved = false,
  });

  static QuranMemoCard? from(Object? v) {
    if (v is! Map) return null;
    final m = hubMap(v);
    return QuranMemoCard(
      surah: hubInt(m['surah']),
      ayah: hubInt(m['ayah']),
      box: hubInt(m['box'], 1),
      dueAt: hubUtc(m['due_at']),
      untested: m['untested'] == true,
      lapses: hubInt(m['lapses']),
      reviews: hubInt(m['reviews']),
      lastKind: hubStrN(m['last_kind']),
      lastAt: hubUtc(m['last_at']),
      learnedAt: hubUtc(m['learned_at']),
      moved: m['moved'] == true,
    );
  }

  final int surah, ayah, box, lapses, reviews;
  final DateTime? dueAt, lastAt, learnedAt;

  /// Learned, never tested.
  final bool untested;
  final String? lastKind;

  /// A test's answer: this test moved the card.
  final bool moved;
}

/// What is left of today's goal in one active plan.
class QuranTodayPlan {
  const QuranTodayPlan({required this.plan, this.goal = 0, this.learnedToday = 0, this.ayat = const []});

  factory QuranTodayPlan.fromJson(Map<String, dynamic> m) => QuranTodayPlan(
        plan: QuranMemoPlan.fromJson(m['plan']),
        goal: hubInt(m['goal']),
        learnedToday: hubInt(m['learned_today']),
        ayat: [for (final a in hubMaps(m['ayat'])) QuranAyah.fromJson(a)],
      );

  final QuranMemoPlan plan;
  final int goal, learnedToday;

  /// Empty = today's goal is met.
  final List<QuranAyah> ayat;
}

/// `GET /me/quran/today`.
class QuranToday {
  const QuranToday({
    this.date,
    this.plans = const [],
    this.due = const [],
    this.newCount = 0,
    this.dueTotal = 0,
    this.learnedToday = 0,
    this.goal = 0,
    this.cards = 0,
    this.basmala = '',
    this.attribution,
  });

  factory QuranToday.fromJson(Object? v) {
    final m = hubMap(v), c = hubMap(m['counts']);
    final due = [for (final a in hubMaps(m['due'])) QuranAyah.fromJson(a)];
    return QuranToday(
      date: DateTime.tryParse(hubStr(m['date'])),
      plans: [for (final n in hubMaps(m['new'])) QuranTodayPlan.fromJson(n)],
      due: due,
      newCount: hubInt(c['new']),
      dueTotal: hubInt(c['due_total'], due.length),
      learnedToday: hubInt(c['learned_today']),
      goal: hubInt(c['goal']),
      cards: hubInt(c['cards']),
      basmala: hubStr(m['basmala']),
      attribution: QuranAttribution.from(m['attribution']),
    );
  }

  final DateTime? date;
  final List<QuranTodayPlan> plans;

  /// At most 60 ayat, each with its [QuranAyah.card]; [dueTotal] is the real number.
  final List<QuranAyah> due;
  final int newCount, dueTotal, learnedToday, goal, cards;
  final String basmala;
  final QuranAttribution? attribution;
}

/// `POST /me/quran/today/learned`.
typedef QuranLearned = ({int created, int already, int cards, List<QuranMemoPlan> plans});

// ── tests ────────────────────────────────────────────────────────────────────

/// What a test is about.
class QuranTestScope {
  const QuranTestScope._(this._json);

  /// The cards due today.
  const QuranTestScope.due() : this._(const {'type': 'due'});

  /// Due, and learned today.
  const QuranTestScope.today() : this._(const {'type': 'today'});

  QuranTestScope.plan(int planId) : this._({'type': 'plan', 'plan_id': planId});

  /// [type] `surah` | `pages` | `juz`.
  QuranTestScope.range(String type, int from, [int? to]) : this._({'type': type, 'from_no': from, 'to_no': ?to});

  QuranTestScope.ayat(int surah, {int? from, int? to}) : this._({'type': 'ayat', 'surah': surah, 'from_ayah': ?from, 'to_ayah': ?to});

  final Map<String, dynamic> _json;
  Map<String, dynamic> toJson() => _json;
}

const List<String> kQuranTestKinds = ['missing_word', 'next_ayah', 'order', 'which_surah'];

/// One question. The answer handed to [QuranHubApi.submitTest]:
///   missing_word   an option's index (int) or the typed word (String; harakat do not matter)
///   next_ayah      an option's index
///   order          the option indexes in the right order (`List<int>`)
///   which_surah    an option's index into [surahOptions]
class QuranTestQuestion {
  const QuranTestQuestion({
    required this.key,
    required this.kind,
    this.surah,
    this.ayah,
    this.words = const [],
    this.index = -1,
    this.options = const [],
    this.surahOptions = const [],
    this.typed = false,
    this.prompt,
    this.text = '',
    this.count = 0,
  });

  factory QuranTestQuestion.fromJson(Map<String, dynamic> m) {
    final words = m['words'], options = m['options'];
    return QuranTestQuestion(
      key: hubStr(m['key']),
      kind: hubStr(m['kind']),
      surah: hubIntN(m['surah']),
      ayah: hubIntN(m['ayah']),
      words: [if (words is List) for (final w in words) w == null ? null : '$w'],
      index: hubInt(m['index'], -1),
      options: [if (options is List) for (final o in options) if (o is String) o],
      surahOptions: [for (final o in hubMaps(options)) (number: hubInt(o['number']), name: HubText.fields(o, 'name'))],
      typed: m['typed'] == true,
      prompt: m['prompt'] is Map ? QuranAyah.fromJson(hubMap(m['prompt'])) : null,
      text: hubStr(m['text']),
      count: hubInt(m['count']),
    );
  }

  /// Stable (`kind:surah:ayah`): the `ref` of "hide this question". NEVER shown: for which_surah it names the answer.
  final String key;
  final String kind;

  /// Null for which_surah.
  final int? surah, ayah;

  /// missing_word: the ayah's words, null at [index].
  final List<String?> words;
  final int index;
  final List<String> options;
  final List<({int number, HubText name})> surahOptions;

  /// missing_word: the word may be typed too.
  final bool typed;

  /// next_ayah: the ayah shown.
  final QuranAyah? prompt;

  /// which_surah: the ayah shown.
  final String text;

  /// order: how many ayat.
  final int count;

  /// A kind this app can draw (a newer server's is left out of the test).
  bool get supported => switch (kind) {
        'missing_word' => index >= 0 && index < words.length && (options.isNotEmpty || typed),
        'next_ayah' => prompt != null && options.length > 1,
        'order' => options.length > 1,
        'which_surah' => text.isNotEmpty && surahOptions.length > 1,
        _ => false,
      };
}

class QuranTestDraw {
  const QuranTestDraw({required this.token, this.questions = const [], this.learnedOnly = false, this.expiresInS = 10800, this.attribution});

  factory QuranTestDraw.fromJson(Object? v) {
    final m = hubMap(v);
    return QuranTestDraw(
      token: hubStr(m['token']),
      questions: [for (final q in hubMaps(m['questions']).map(QuranTestQuestion.fromJson)) if (q.supported) q],
      learnedOnly: m['learned_only'] == true,
      expiresInS: hubInt(m['expires_in_s'], 10800),
      attribution: QuranAttribution.from(m['attribution']),
    );
  }

  final String token;
  final List<QuranTestQuestion> questions;
  final bool learnedOnly;
  final int expiresInS;
  final QuranAttribution? attribution;
}

class QuranTestAnswer {
  const QuranTestAnswer({
    required this.key,
    required this.kind,
    this.right = false,
    this.skipped = false,
    this.excluded = false,
    this.correctIndex,
    this.correctOrder = const [],
    this.correctText = '',
    this.correctAyat = const [],
    this.correctSurah,
    this.cards = const [],
  });

  factory QuranTestAnswer.fromJson(Map<String, dynamic> m) {
    final c = hubMap(m['correct']), s = hubMap(c['surah']);
    return QuranTestAnswer(
      key: hubStr(m['key']),
      kind: hubStr(m['kind']),
      right: m['right'] == true,
      skipped: m['skipped'] == true,
      excluded: m['excluded'] == true,
      correctIndex: hubIntN(c['index']),
      correctOrder: hubInts(c['order']),
      correctText: hubStr(c['word'] ?? c['text']),
      correctAyat: [for (final a in hubMaps(c['ayat'])) (surah: hubInt(a['surah']), ayah: hubInt(a['ayah']))],
      correctSurah: s.isEmpty ? null : (number: hubInt(s['number']), name: HubText.fields(s, 'name')),
      cards: [for (final x in hubMaps(m['cards'])) QuranMemoCard.from(x)!],
    );
  }

  final String key, kind;
  final bool right, skipped;

  /// Hidden by the student during the test, so it is not in `total` (api_reports.md §1.1).
  final bool excluded;
  final int? correctIndex;

  /// order: the option indexes in the right order, and the ayat they are.
  final List<int> correctOrder;
  final List<({int surah, int ayah})> correctAyat;

  /// missing_word: the word; next_ayah: the ayah.
  final String correctText;

  /// which_surah.
  final ({int number, HubText name})? correctSurah;
  final List<QuranMemoCard> cards;
}

class QuranTestResult {
  const QuranTestResult({this.score = 0, this.total = 0, this.answered = 0, this.stars = 0, this.results = const [], this.cardsMoved = 0, this.attribution});

  factory QuranTestResult.fromJson(Object? v) {
    final m = hubMap(v);
    return QuranTestResult(
      score: hubInt(m['score']),
      total: hubInt(m['total']),
      answered: hubInt(m['answered']),
      stars: hubInt(m['stars']).clamp(0, 3),
      results: [for (final r in hubMaps(m['results'])) QuranTestAnswer.fromJson(r)],
      cardsMoved: hubInt(m['cards_moved']),
      attribution: QuranAttribution.from(m['attribution']),
    );
  }

  final int score, total, answered, stars, cardsMoved;
  final List<QuranTestAnswer> results;
  final QuranAttribution? attribution;
}

// ── progress ─────────────────────────────────────────────────────────────────

class QuranSurahStanding {
  const QuranSurahStanding({
    required this.surah,
    this.memorized = 0,
    this.total = 0,
    this.percent = 0,
    this.logAyahs = 0,
    this.cardAyahs = 0,
    this.due = 0,
    this.weak = 0,
  });

  factory QuranSurahStanding.fromJson(Map<String, dynamic> m) => QuranSurahStanding(
        surah: hubInt(m['surah']),
        memorized: hubInt(m['memorized_ayahs']),
        total: hubInt(m['total_ayahs']),
        percent: hubDbl(m['percent']),
        logAyahs: hubInt(m['log_ayahs']),
        cardAyahs: hubInt(m['card_ayahs']),
        due: hubInt(m['due']),
        weak: hubInt(m['weak']),
      );

  /// [logAyahs] the teacher's log, [cardAyahs] the student's own cards, [due] to review today, [weak] back in box 1.
  final int surah, memorized, total, logAyahs, cardAyahs, due, weak;
  final double percent;
}

/// `GET /me/quran/progress`: [base] is what the app had (QuranProgress), the rest is the hub's.
class QuranHubProgress {
  const QuranHubProgress({
    required this.base,
    this.surahs = const [],
    this.juz = const [],
    this.logTotal = 0,
    this.cardsTotal = 0,
    this.cardsDue = 0,
    this.cardsWeak = 0,
    this.byBox = const {},
    this.plans = const [],
  });

  factory QuranHubProgress.fromJson(Object? v) {
    final m = hubMap(v), c = hubMap(m['cards']);
    return QuranHubProgress(
      base: QuranProgress.fromJson(m),
      surahs: [for (final s in hubMaps(m['surahs'])) QuranSurahStanding.fromJson(s)],
      juz: [
        for (final j in hubMaps(m['juz']))
          (juz: hubInt(j['juz']), percent: hubDbl(j['percent']), memorized: hubInt(j['memorized_ayahs']), total: hubInt(j['total_ayahs'])),
      ],
      logTotal: hubInt(m['log_total']),
      cardsTotal: hubInt(c['total']),
      cardsDue: hubInt(c['due']),
      cardsWeak: hubInt(c['weak']),
      byBox: {
        for (final e in hubMap(c['by_box']).entries)
          if (int.tryParse(e.key) case final int box) box: hubInt(e.value),
      },
      plans: QuranMemoPlan.listFrom(m['plans']),
    );
  }

  final QuranProgress base;
  final List<QuranSurahStanding> surahs;
  final List<({int juz, double percent, int memorized, int total})> juz;
  final int logTotal, cardsTotal, cardsDue, cardsWeak;

  /// Box 1–5 → cards.
  final Map<int, int> byBox;
  final List<QuranMemoPlan> plans;
}

// ── calls ────────────────────────────────────────────────────────────────────

class QuranHubApi {
  QuranHubApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  static QuranSurahIndex? _index;

  /// The index once [surahs] loaded it in this run (null before): a page that must not ask for it reads names here.
  static QuranSurahIndex? get cachedSurahs => _index;

  /// Loaded once per app run (the text never changes while it runs).
  Future<QuranSurahIndex> surahs() async {
    final hit = _index;
    if (hit != null) return hit;
    final r = QuranSurahIndex.fromJson(await readThrough('quran.hub.surahs', () => _api.get('/api/v1/quran/surahs')));
    return r.surahs.isEmpty ? r : _index = r;
  }

  Future<QuranPassage> surah(int n, {int? from, int? to, String? reciter}) async => QuranPassage.fromJson(await readThrough(
      'quran.hub.surah.$n.${from ?? ''}.${to ?? ''}.${reciter ?? ''}',
      () => _api.get('/api/v1/quran/surahs/$n/ayat', queryParams: {'from': ?from, 'to': ?to, 'reciter': ?reciter})));

  /// 1–604.
  Future<QuranPassage> page(int p, {String? reciter}) async => QuranPassage.fromJson(await readThrough(
      'quran.hub.page.$p.${reciter ?? ''}', () => _api.get('/api/v1/quran/pages/$p', queryParams: {'reciter': ?reciter})));

  /// 1–30.
  Future<QuranPassage> juz(int n, {String? reciter}) async => QuranPassage.fromJson(await readThrough(
      'quran.hub.juz.$n.${reciter ?? ''}', () => _api.get('/api/v1/quran/juz/$n', queryParams: {'reciter': ?reciter})));

  /// Never cached (file header).
  Future<QuranHubState> hub() async => QuranHubState.fromJson(await _api.get('/api/v1/me/quran/hub'));

  /// Only what is given changes. [reminderPerWeek] 0–7, [dailyGoalAyat] 1–50.
  Future<QuranHubState> saveHub({bool? enabled, int? reminderPerWeek, List<String>? reminderKinds, bool? notify, int? dailyGoalAyat}) async =>
      QuranHubState.fromJson(await _api.put('/api/v1/me/quran/hub', body: {
        'enabled': ?enabled,
        'reminder_per_week': ?reminderPerWeek,
        'reminder_kinds': ?reminderKinds,
        'notify': ?notify,
        'daily_goal_ayat': ?dailyGoalAyat,
      }));

  /// [max] = how many plans one student may have.
  Future<({List<QuranMemoPlan> items, int max})> plans({bool archived = false}) async {
    final m = hubMap(await readThrough(
        'quran.hub.plans.$archived', () => _api.get('/api/v1/me/quran/plans', queryParams: {if (archived) 'archived': true})));
    return (items: QuranMemoPlan.listFrom(m['items']), max: hubInt(m['max']));
  }

  /// [scope] `surah` | `pages` | `juz`. 409 `quran_plan_exists {plan_id}`, `quran_plan_limit`.
  Future<QuranMemoPlan> createPlan({required String scope, required int fromNo, int? toNo, int? dailyGoal}) async =>
      QuranMemoPlan.fromJson(await _api.post('/api/v1/me/quran/plans',
          body: {'scope': scope, 'from_no': fromNo, 'to_no': ?toNo, 'daily_goal': ?dailyGoal}));

  /// [state] `active` | `paused` | `archived`.
  Future<QuranMemoPlan> updatePlan(int id, {int? dailyGoal, String? state}) async =>
      QuranMemoPlan.fromJson(await _api.put('/api/v1/me/quran/plans/$id', body: {'daily_goal': ?dailyGoal, 'state': ?state}));

  /// Archived: the cards stay.
  Future<void> deletePlan(int id) => _api.delete('/api/v1/me/quran/plans/$id');

  Future<QuranToday> today({String? reciter}) async => QuranToday.fromJson(
      await readThrough('quran.hub.today', () => _api.get('/api/v1/me/quran/today', queryParams: {'reciter': ?reciter})));

  /// "I memorised these": [refs] are [QuranAyah.ref] (`"112:1"`, 1–100).
  Future<QuranLearned> learned(List<String> refs) async {
    final m = hubMap(await _api.post('/api/v1/me/quran/today/learned', body: {'ayat': refs}));
    return (
      created: hubInt(m['created']),
      already: hubInt(m['already']),
      cards: hubInt(m['cards']),
      plans: QuranMemoPlan.listFrom(m['plans']),
    );
  }

  /// [count] 1–30 (null = 10); [kinds] null = all four. 409 `quran_no_questions`.
  Future<QuranTestDraw> drawTest(QuranTestScope scope, {List<String>? kinds, int? count, bool? learnedOnly}) async =>
      QuranTestDraw.fromJson(await _api.post('/api/v1/me/quran/tests/draw',
          body: {'scope': scope.toJson(), 'kinds': ?kinds, 'count': ?count, 'learned_only': ?learnedOnly}));

  /// [answers]: question key → answer ([QuranTestQuestion]); a question left out is skipped. The same token again moves
  /// the cards once, so a retry is safe.
  Future<QuranTestResult> submitTest(String token, Map<String, Object> answers) async =>
      QuranTestResult.fromJson(await _api.post('/api/v1/me/quran/tests/submit', body: {
        'token': token,
        'answers': [for (final e in answers.entries) {'key': e.key, 'answer': e.value}],
      }));

  /// The same cached answer as QuranApi.myProgress.
  Future<QuranHubProgress> progress() async =>
      QuranHubProgress.fromJson(await readThrough('quran.progress.mine', () => _api.get('/api/v1/me/quran/progress')));
}
