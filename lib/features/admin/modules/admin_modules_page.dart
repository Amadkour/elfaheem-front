// lib/features/admin/modules/admin_modules_page.dart
//
// SUPER ADMIN: module switches (learning hub phase 6, D-1348), kill switch `admin.modules`. Four tabs (the
// reference's SupPlatform screen=modules): Modules (below), Features (the AdminFeaturesPage list), Emergency (four
// kill-switch keys of the same catalog, each stopped everywhere behind a typed confirm word) and AI controls.
//
//   AdminModulesPage     the scope on the hero (platform · a country · an organization) → one card per module (store, games,
//                        quran, self_learning) built from the server's `fields`, each value with where it comes from (set here ·
//                        from the platform · the default) and "use inherited"; on a country, the student tab
//                        switches of that country. ONE Save writes every changed card.
//   ModuleSettingsCard   one module's fields over plain values (tested by the layout harness).
//   CountryTabsCard      the four student tab switches of a country over plain values.
//
// Resolution on the server: defaults ← platform ← country ← organization (the organization wins). The admin view
// of a country / an organization shows what it inherits from the platform row.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_time_picker.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/self_learning/admin/sl_admin_page.dart' show SlAdminPage;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_icons.dart';
import '../content/hub_switches_section.dart';
import '../../org/org_v3.dart' show orgCall;
import '../admin_ai_controls.dart' show AiControlsSection;
import '../admin_common.dart' show ErrorRetry, asMapList, t;
import '../admin_feature_guide.dart' show AdminFeatureGuidePage;
import '../admin_features_page.dart' show AdminFeaturesPage;
import '../models/ai_models_page.dart' show AiModelsPage;
import '../sup/sup_parts_d.dart';
import 'module_settings_api.dart';
import 'package:flutter_education_app/features/quran/admin/quran_admin_page.dart' show QuranAdminPage;
import '../sup/sup_kit.dart';

// ── texts ────────────────────────────────────────────────────────────────────

(String, String) moduleTitle(String module) => switch (module) {
      'store' => (t('المتجر الرقمي', 'Digital store'),
          t('الكتب والملخصات: الدفع بالنقاط، بيع المعلمين، والتنزيلات', 'Books and summaries: points, teachers selling, downloads')),
      'games' => (t('الألعاب التعليمية', 'Learning games'), t('النقاط والعملات والأبطال والاستراحة', 'Points, coins, champions and breaks')),
      'quran' => (t('تحفيظ القرآن', 'Quran memorization'),
          t('قواعد المعلمين والحجز وتسجيل الحفظ', 'Rules for teachers, booking and logging memorization')),
      'self_learning' => (t('التعلّم الذاتي اليومي', 'Daily self-learning'),
          t('دروس قصيرة وأسئلة مراجعة تصل الطالب خلال اليوم', 'Short lessons and review questions delivered to students through the day')),
      _ => (module, ''),
    };

IconData moduleIcon(String module) => switch (module) {
      'store' => Icons.storefront_rounded,
      'games' => Icons.sports_esports_rounded,
      'quran' => Icons.menu_book_rounded,
      'self_learning' => Icons.auto_stories_rounded,
      _ => Icons.tune_rounded,
    };

/// (title, plain explanation) of a field.
(String, String) moduleFieldText(String module, String key) => switch ('$module.$key') {
      'store.points_enabled' => (t('الدفع بالنقاط', 'Pay with points'),
          t('يستطيع المشتري دفع ثمن عناصر المتجر من رصيد نقاطه.', 'Buyers can pay for store items from their points balance.')),
      'store.teacher_items' => (t('المعلمون يبيعون عناصرهم', 'Teachers sell their own items'),
          t('يضيف المعلم كتبه وملخصاته إلى المتجر ويبيعها.', 'Teachers add their own books and summaries to the store and sell them.')),
      'store.review_required' => (t('مراجعة عناصر المعلمين أولاً', 'Review teachers\' items first'),
          t('عند التشغيل ينتظر كل عنصر يرسله المعلم مراجعتك قبل أن يراه المشترون. عند الإيقاف يظهر بمجرد نشره.',
              'On: every item a teacher sends waits for your review before buyers see it. Off: it shows as soon as it is published.')),
      'store.download_daily_limit' => (t('التنزيلات في اليوم', 'Downloads per day'),
          t('أقصى عدد ملفات ينزّلها المشتري الواحد من مكتبته في اليوم.', 'The most files one buyer can download from their library in a day.')),
      'games.points_rewards' => (t('نقاط مقابل اللعب', 'Points for playing'),
          t('يكسب الطالب نقاطاً عن كل لعبة ينهيها بنجمة على الأقل (ويجب أن يكون مفتاح مكافآت الألعاب مفعّلاً).',
              'Students earn points for a game finished with at least one star (the games rewards switch must be on too).')),
      'games.points_daily_cap' => (t('حد النقاط اليومي', 'Daily points cap'),
          t('أقصى ما يكسبه الطالب الواحد من الألعاب في اليوم.', 'The most points one student can earn from games in a day.')),
      'games.champions' => (t('أبطال المؤسسات', "Organizations' champions"),
          t('تحصل كل مؤسسة على قائمة أبطال خاصة بطلابها.', 'Every organization gets a champions list of its own students.')),
      'games.champions_daily' => (t('أبطال اليوم', 'Champions of the day'),
          t('تُعلن أسماء الفائزين بعد نهاية كل يوم.', 'The winners are announced after each day ends.')),
      'games.champions_weekly' => (t('أبطال الأسبوع', 'Champions of the week'),
          t('تُعلن أسماء الفائزين بعد نهاية كل أسبوع.', 'The winners are announced after each week ends.')),
      'games.champions_daily_scope' => (t('من يتنافس في أبطال اليوم', 'Who competes for the day'),
          t('يتنافس الطالب مع من هم في عمره، أو مع جميع الطلاب.', 'A student competes with their own age, or with every student.')),
      'games.champions_top_n' => (t('عدد الفائزين', 'Number of winners'), t('من ١ إلى ١٠ فائزين في كل مرة.', 'From 1 to 10 winners each time.')),
      'games.champions_min_players' => (t('أقل عدد من اللاعبين', 'Fewest players'),
          t('لا يُعلن فائزون إذا كان عدد المتنافسين أقل من هذا.', 'No winners are announced with fewer players than this.')),
      'games.ranked_attempts_per_game' => (t('المحاولات المحسوبة لكل لعبة', 'Attempts that count, per game'),
          t('بعدها يلعب الطالب للتدريب دون أن تُحسب النتيجة في المنافسة.', 'After them the student plays for practice and the result does not count in the competition.')),
      'games.games_per_day_cap' => (t('الألعاب المحسوبة في اليوم', 'Games that count in a day'),
          t('تُحسب للطالب أفضل نتائجه بهذا العدد فقط.', 'Only this many of the best results of a student count.')),
      'games.week_start' => (t('أول أيام الأسبوع', 'First day of the week'), t('منه تبدأ منافسة الأسبوع.', 'The competition of the week starts on it.')),
      'games.play_now' => (t('زر اللعب في صفحة الدورة', 'Play button on the course page'),
          t('يفتح الطالب لعبة قصيرة من صفحة دورته.', 'Students open a short game from the page of their course.')),
      'games.break_reminders' => (t('التذكير بالاستراحة', 'Break reminders'),
          t('يُقترح على الطالب لعب قصير بعد مدة من المذاكرة.', 'A short game is suggested to the student after studying for a while.')),
      'games.study_minutes' => (t('دقائق المذاكرة قبل الاستراحة', 'Study minutes before a break'), t('من ١٠ إلى ١٨٠ دقيقة.', 'From 10 to 180 minutes.')),
      'games.break_max_minutes' => (t('أطول استراحة بالدقائق', 'Longest break, in minutes'), t('من ٣ إلى ٣٠ دقيقة.', 'From 3 to 30 minutes.')),
      'games.parent_summary' => (t('ملخص اللعب لولي الأمر', 'Summary for parents'),
          t('يرى ولي الأمر وقت اللعب وعدد الألعاب التي أنهاها ابنه.', 'Parents see how long their child played and how many games were finished.')),
      'games.srs' => (t('إعادة الأسئلة التي أخطأ فيها', 'Bring missed questions back'),
          t('يعود السؤال الذي أخطأ فيه الطالب بعد أيام حتى يتقنه.', 'A question the student missed comes back after some days until it is learned.')),
      'games.coins_daily_cap' => (t('حد العملات اليومي', 'Daily coins cap'), t('أقصى ما يكسبه الطالب من العملات في اليوم.', 'The most coins one student can earn in a day.')),
      'games.daily_game_id' => (t('رقم لعبة تحدي اليوم', 'Number of the daily challenge game'),
          t('اكتب ٠ ليختار التطبيق لعبة مختلفة كل يوم.', 'Write 0 and the app picks another game every day.')),
      'games.daily_coins' => (t('عملات تحدي اليوم', 'Coins of the daily challenge'), t('ما يكسبه الطالب عند إنهاء تحدي اليوم.', 'What a student earns for finishing it.')),
      'quran.teacher_verification_required' => (t('المعلمون الموثَّقون فقط', 'Verified teachers only'),
          t('لا يظهر في القائمة ولا يُحجز إلا المعلم الذي وثّقته.', 'Only teachers you have verified are listed and can be booked.')),
      'quran.content_review_required' => (t('مراجعة بطاقات المعلمين', 'Review teacher cards'),
          t('تنتظر بطاقة المعلم التعريفية مراجعتك قبل نشرها.', 'A teacher\'s profile card waits for your review before it is published.')),
      'quran.gender_matching' => (t('جنس المعلم والطالب', 'Teacher and student gender'),
          t('هل يشترط أن يكون المعلم من جنس الطالب نفسه عند الحجز.', 'Whether a booking needs the teacher and the student to be of the same gender.')),
      'quran.self_log' => (t('الطالب يسجل حفظه بنفسه', 'Students log their own progress'),
          t('يسجل الطالب ما حفظه بنفسه. عند الإيقاف يسجله معلمه فقط.', 'Students record what they memorized themselves. Off: only their teacher records it.')),
      'self_learning.enabled' => (t('تشغيل التعلّم الذاتي', 'Self-learning on'),
          t('يصل الطلاب درس قصير أو سؤال مراجعة عدة مرات في اليوم.', 'Students get a short lesson or a review question a few times a day.')),
      'self_learning.subject_quran' => (t('مادة القرآن', 'Subject: Quran'), ''),
      'self_learning.subject_tajweed' => (t('مادة التجويد', 'Subject: Tajweed'), ''),
      'self_learning.subject_fiqh' => (t('مادة الفقه', 'Subject: Fiqh'), ''),
      'self_learning.subject_nahw' => (t('مادة النحو', 'Subject: Grammar'),
          t('المواد المفعّلة فقط تصل منها الدروس والأسئلة.', 'Lessons and questions come only from the subjects switched on.')),
      'self_learning.interval_minutes' => (t('الفاصل بين رسالتين', 'Time between two deliveries'),
          t('أقل وقت بين درس وآخر للطالب الواحد.', 'The shortest time between two deliveries to one student.')),
      'self_learning.daily_limit' => (t('الحد اليومي', 'Daily limit'),
          t('أقصى عدد دروس وأسئلة تصل الطالب في اليوم.', 'The most lessons and questions one student gets in a day.')),
      'self_learning.active_from_min' => (t('بداية أوقات النشاط', 'Active hours start'), t('بتوقيت مؤسسة الطالب، وإلا بتوقيت المنصة.', "In the student's organization's time zone, else the platform's.")),
      'self_learning.active_to_min' => (t('نهاية أوقات النشاط', 'Active hours end'), ''),
      'self_learning.quiet_from_min' => (t('بداية وقت الهدوء', 'Quiet hours start'),
          t('لا يصل شيء في وقت الهدوء، حتى داخل أوقات النشاط.', 'Nothing is delivered in quiet hours, even inside active hours.')),
      'self_learning.quiet_to_min' => (t('نهاية وقت الهدوء', 'Quiet hours end'), ''),
      'self_learning.student_can_toggle' => (t('الطالب يشغّلها ويوقفها', 'Students can switch it on and off'),
          t('يختار الطالب تشغيل الدروس اليومية وموادها. عند الإيقاف تديرها أنت فقط.',
              'Students choose whether they get daily lessons and from which subjects. Off: only you decide.')),
      'self_learning.notify' => (t('إشعار عند الوصول', 'Notify on delivery'),
          t('يصل الطالب إشعار مع كل درس أو سؤال.', 'Students get a notification with each lesson or question.')),
      _ => (key, ''),
    };

/// "Stop payments on the whole platform?"; a name that already ends with "on the platform" doesn't repeat it.
String supKillQuestion(String name) =>
    'a2d_kill_q'.tr.replaceAll('{x}', name.replaceAll(' في المنصة', '').replaceAll(' on the platform', ''));

/// The self-learning interval choices (minutes).
const kSlIntervalChoices = [30, 60, 120, 180, 240, 360, 480, 720, 1440];

String slIntervalText(int m) => m % 60 == 0
    ? (m == 60 ? t('كل ساعة', 'Every hour') : countText(m ~/ 60,
            ar1: 'كل ساعة', ar2: 'كل ساعتين', arFew: 'كل {n} ساعات', arMany: 'كل {n} ساعة', en1: 'Every hour', en: 'Every {n} hours'))
    : t('كل ${appNumber(m)} دقيقة', 'Every $m minutes');

/// The self-learning fields drawn as a time of day: minutes after midnight in the student's zone (CONTRACT C7).
const _slTimeKeys = {'active_from_min', 'active_to_min', 'quiet_from_min', 'quiet_to_min'};

TimeOfDay? _timeOfMinutes(dynamic v) {
  final m = v is num ? v.toInt() : int.tryParse('${v ?? ''}');
  if (m == null || m < 0 || m >= 1440) return null;
  return TimeOfDay(hour: m ~/ 60, minute: m % 60);
}

String moduleChoiceText(String module, String key, String choice) => switch ('$module.$key.$choice') {
      'games.week_start.sat' => t('السبت', 'Saturday'),
      'games.week_start.sun' => t('الأحد', 'Sunday'),
      'games.week_start.mon' => t('الاثنين', 'Monday'),
      'games.champions_daily_scope.age' => t('من هم في عمره', 'Their own age'),
      'games.champions_daily_scope.platform' => t('جميع الطلاب', 'Every student'),
      'quran.gender_matching.off' => t('بلا شرط', 'No rule'),
      'quran.gender_matching.same' => t('الجنس نفسه فقط (يُرفض الحجز غير ذلك)', 'Same gender only (other bookings are refused)'),
      'quran.gender_matching.prefer' => t('تفضيل الجنس نفسه (يظهر أولاً)', 'Prefer the same gender (listed first)'),
      _ => choice,
    };

/// The short form of a choice, for the module card's line.
String moduleChoiceShort(String module, String key, String choice) => switch ('$module.$key.$choice') {
      'quran.gender_matching.same' => t('الجنس نفسه', 'Same gender'),
      'quran.gender_matching.prefer' => t('يُفضَّل الجنس نفسه', 'Same preferred'),
      _ => moduleChoiceText(module, key, choice),
    };

/// The module's own colours.
KitTone moduleTone(BuildContext context, String module) {
  final kit = context.colors.kit;
  return switch (module) {
    'store' => kit.accent(AppAccent.pink),
    'games' => kit.accent(AppAccent.grape),
    'quran' => kit.accent(AppAccent.mint),
    'self_learning' => kit.accent(AppAccent.sky),
    _ => supRoleTone(context),
  };
}

/// The feature key that shows or hides a module for students (self-learning has its own `enabled` setting).
const _moduleFeature = {'store': 'student_tab_store', 'games': 'student_tab_games', 'quran': 'student_tab_quran'};

String countryTabText(String key) => switch (key) {
      'student_tab_store' => t('المتجر', 'Store'),
      'student_tab_games' => t('الألعاب', 'Games'),
      'student_tab_quran' => t('القرآن', 'Quran'),
      'student_tab_nahw' => t('النحو', 'Grammar (nahw)'),
      'student_tab_self_learning' => t('التعلّم الذاتي اليومي', 'Daily self-learning'),
      _ => key,
    };

/// Field order per module (unknown keys from the server follow). `review_required` sits right after `teacher_items`.
const _fieldOrder = {
  'store': ['points_enabled', 'teacher_items', 'review_required', 'download_daily_limit'],
  'games': ['points_rewards', 'points_daily_cap', 'coins_daily_cap', 'daily_coins', 'daily_game_id', 'champions', 'champions_daily',
    'champions_daily_scope', 'champions_weekly', 'week_start', 'champions_top_n', 'champions_min_players', 'ranked_attempts_per_game',
    'games_per_day_cap', 'srs', 'play_now', 'break_reminders', 'study_minutes', 'break_max_minutes', 'parent_summary'],
  'quran': ['teacher_verification_required', 'content_review_required', 'gender_matching', 'self_log'],
  'self_learning': ['enabled', 'interval_minutes', 'daily_limit', 'student_can_toggle', 'notify', 'subject_quran', 'subject_tajweed',
    'subject_fiqh', 'subject_nahw', 'active_from_min', 'active_to_min', 'quiet_from_min', 'quiet_to_min'],
};

List<ModuleField> orderedFields(ModuleView v) {
  final order = _fieldOrder[v.module] ?? const <String>[];
  final byKey = {for (final f in v.fields) f.key: f};
  return [
    for (final k in order)
      if (byKey[k] != null) byKey[k]!,
    for (final f in v.fields)
      if (!order.contains(f.key)) f,
  ];
}

bool sameValues(Map<String, dynamic> a, Map<String, dynamic> b) =>
    a.length == b.length && a.entries.every((e) => b.containsKey(e.key) && b[e.key] == e.value);

String moduleValueText(String module, ModuleField f, dynamic v) {
  if (v is bool) return v ? t('يعمل', 'On') : t('متوقف', 'Off');
  if (module == 'self_learning' && _slTimeKeys.contains(f.key) && v is num) return AppTime.clockMinutes(v.toInt());
  if (module == 'self_learning' && f.key == 'interval_minutes' && v is num) return slIntervalText(v.toInt());
  if (f.type == 'str') return moduleChoiceShort(module, f.key, '$v');
  return v is num ? appNumber(v) : '$v';
}

// ── the page ─────────────────────────────────────────────────────────────────

class AdminModulesPage extends StatefulWidget {
  const AdminModulesPage({super.key, this.api = const ModuleSettingsApi(), this.initialCountry, this.initialTab = 0});

  final ModuleSettingsApi api;

  /// The tab it opens on: 0 modules, 1 features, 2 emergency stop, 3 AI.
  final int initialTab;

  /// Opens on this country's scope (a country code), else on the platform.
  final String? initialCountry;

  @override
  State<AdminModulesPage> createState() => _AdminModulesPageState();
}

class _AdminModulesPageState extends State<AdminModulesPage> {
  late int _scope = widget.initialCountry == null ? 0 : 1;
  late String? _country = widget.initialCountry;
  int? _orgId;
  List<ModuleCountry>? _countries;
  List<ModuleOrg>? _orgs;
  String? _pickerError;

  final Map<String, ModuleView> _views = {};
  final Map<String, Map<String, dynamic>> _drafts = {};
  final Map<String, String> _errors = {};
  bool _loading = false;
  bool _saving = false;
  DateTime? _loadedAt;
  int _rev = 0;
  int _gen = 0;
  List<String>? _tabsDraft;

  String get _scopeName => kModuleScopes[_scope];

  String? get _scopeKey => switch (_scopeName) {
        'country' => _country,
        'org' => _orgId?.toString(),
        _ => null,
      };

  bool get _ready => _scopeName == 'platform' || _scopeKey != null;

  ModuleCountry? get _countryRow {
    for (final c in _countries ?? const <ModuleCountry>[]) {
      if (c.code == _country) return c;
    }
    return null;
  }

  bool get _tabsDirty {
    final c = _countryRow;
    final d = _tabsDraft;
    if (c == null || d == null) return false;
    return {...c.disabled}.difference({...d}).isNotEmpty || {...d}.difference({...c.disabled}).isNotEmpty;
  }

  bool get _dirty =>
      _tabsDirty || _views.entries.any((e) => !sameValues(e.value.values, _drafts[e.key] ?? const {}));

  @override
  void initState() {
    super.initState();
    _loadPicker();
    _load();
    _loadCatalog();
  }

  Future<void> _load() async {
    final gen = ++_gen;
    if (!_ready) {
      setState(() {
        _views.clear();
        _drafts.clear();
        _errors.clear();
      });
      return;
    }
    setState(() => _loading = true);
    final results = await Future.wait([for (final m in kModuleKeys) widget.api.load(m, _scopeName, _scopeKey)]);
    if (!mounted || gen != _gen) return;
    setState(() {
      _loading = false;
      _loadedAt = DateTime.now();
      _rev++;
      _views.clear();
      _drafts.clear();
      _errors.clear();
      for (var i = 0; i < kModuleKeys.length; i++) {
        final m = kModuleKeys[i];
        final r = results[i];
        if (r.ok && r.value != null) {
          _views[m] = r.value!;
          _drafts[m] = Map<String, dynamic>.from(r.value!.values);
        } else {
          _errors[m] = r.error ?? '';
        }
      }
      final c = _countryRow;
      _tabsDraft = c == null ? null : [...c.disabled];
    });
  }

  Future<void> _loadPicker() async {
    setState(() => _pickerError = null);
    if (_scopeName == 'country' && _countries == null) {
      final r = await widget.api.countries();
      if (!mounted) return;
      setState(() {
        if (!r.ok) {
          _pickerError = r.error;
          return;
        }
        _countries = r.value;
        final c = _countryRow;
        if (_tabsDraft == null && c != null) _tabsDraft = [...c.disabled];
      });
    } else if (_scopeName == 'org' && _orgs == null) {
      final r = await widget.api.orgs();
      if (!mounted) return;
      setState(() => r.ok ? _orgs = r.value : _pickerError = r.error);
    }
  }

  Future<bool> _leaveOk() async => !_dirty || await appConfirmDiscard(context);

  Future<void> _pickScope(int i) async {
    if (i == _scope || !await _leaveOk()) return;
    setState(() => _scope = i);
    _loadPicker();
    _load();
  }

  Future<void> _pickCountry(String? code) async {
    if (code == null || code == _country || !await _leaveOk()) return;
    setState(() => _country = code);
    _load();
  }

  Future<void> _pickOrg(int? id) async {
    if (id == null || id == _orgId || !await _leaveOk()) return;
    setState(() => _orgId = id);
    _load();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final errors = <String>[];
    for (final m in kModuleKeys) {
      final v = _views[m];
      final d = _drafts[m];
      if (v == null || d == null || sameValues(v.values, d)) continue;
      final r = await widget.api.save(m, _scopeName, _scopeKey, d);
      if (!mounted) return;
      if (r.ok && r.value != null) {
        setState(() {
          _views[m] = r.value!;
          _drafts[m] = Map<String, dynamic>.from(r.value!.values);
        });
      } else {
        errors.add('${moduleTitle(m).$1}: ${r.error}');
      }
    }
    final c = _countryRow;
    if (c != null && _tabsDirty) {
      final r = await widget.api.setCountryFeatures(c.code, _tabsDraft!);
      if (!mounted) return;
      if (r.ok) {
        setState(() {
          _countries = [for (final x in _countries!) x.code == c.code ? x.withDisabled(r.value!) : x];
          _tabsDraft = [...r.value!];
        });
      } else {
        errors.add('${t('تبويبات الطلاب', 'Student tabs')}: ${r.error}');
      }
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _rev++;
    });
    showAppNotice(errors.isEmpty ? t('حُفظت الإعدادات', 'Settings saved') : errors.join('\n'), error: errors.isNotEmpty);
  }

  String get _scopeLabel => switch (_scopeName) {
        'country' => _countryRow?.name ?? (_country ?? ''),
        'org' => (_orgs ?? const <ModuleOrg>[]).where((o) => o.id == _orgId).map((o) => o.name).firstOrNull ?? '',
        _ => t('كل المنصة', 'The whole platform'),
      };

  /// The country or the organization whose values are on screen (the scope itself is on the hero).
  Widget? _scopeCard(BuildContext context) {
    final picker = switch (_scopeName) {
      'country' => _countries == null
          ? (_pickerError != null ? ErrorRetry(message: _pickerError!, onRetry: _loadPicker) : const AppListSkeleton(items: 1))
          : AppDropdown<String>(
              key: const ValueKey('modules.country'),
              value: _country,
              decoration: InputDecoration(labelText: t('الدولة', 'Country')),
              items: [for (final c in _countries!) DropdownMenuItem(value: c.code, child: Text('${c.name} (${c.code})'))],
              onChanged: _pickCountry,
            ),
      'org' => _orgs == null
          ? (_pickerError != null ? ErrorRetry(message: _pickerError!, onRetry: _loadPicker) : const AppListSkeleton(items: 1))
          : AppDropdown<int>(
              key: const ValueKey('modules.org'),
              value: _orgId,
              decoration: InputDecoration(labelText: t('المؤسسة', 'Organization')),
              items: [for (final o in _orgs!) DropdownMenuItem(value: o.id, child: Text(o.name))],
              onChanged: _pickOrg,
            ),
      _ => null,
    };
    if (picker == null) return null;
    return SupPanel(children: [
      picker,
      Text(
        t('قيم المنصة تسري على الجميع. الدولة أو المؤسسة تغيّر فقط ما تضبطه، وما تتركه تأخذه من المنصة. عند الطالب: المؤسسة أقوى من الدولة.',
            'Platform values apply everywhere. A country or an organization changes only what it sets and takes the rest from the platform. For a student, the organization wins over the country.'),
        style: AppType.meta(context),
      ),
    ]);
  }

  /// The page that verifies and reviews the Quran teachers (without it the two flags would hide every teacher for
  /// good), and the one with the self-learning lessons and questions.
  List<Widget> _links(BuildContext context, String module) {
    Widget link(String key, String label, Widget Function() page) => AppButton.ghost(
          key: ValueKey('modules.$key'),
          size: AppButtonSize.sm,
          label: label,
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page())),
        );
    return switch (module) {
      'quran' => [link('quran_admin', t('توثيق المعلمين ومراجعتهم', 'Verify and review teachers'), () => const QuranAdminPage())],
      'self_learning' => [link('sl_admin', t('الدروس والأسئلة', 'Lessons and questions'), () => const SlAdminPage())],
      _ => const [],
    };
  }

  /// Whether [module] is on at this scope: self-learning by its own setting, the others by their student tab (the
  /// platform's feature list, or the country's). Null = no switch at this scope.
  bool? _moduleOn(String module) {
    final v = _views[module];
    if (module == 'self_learning') return v == null ? null : v.shown('enabled', _drafts[module] ?? const {}) == true;
    final key = _moduleFeature[module];
    if (key == null) return null;
    if (_scopeName == 'country') return _tabsDraft == null ? null : !_tabsDraft!.contains(key);
    if (_scopeName == 'org') return null;
    final f = _feature(key);
    return f == null ? null : f['hidden_everywhere'] != true;
  }

  void _toggleModule(String module, bool on) {
    if (module == 'self_learning') {
      setState(() => _drafts[module] = {...?_drafts[module], 'enabled': on});
      return;
    }
    final key = _moduleFeature[module]!;
    if (_scopeName == 'country') {
      setState(() => _tabsDraft = on ? [for (final d in _tabsDraft!) if (d != key) d] : [..._tabsDraft!, key]);
      return;
    }
    _setFeature(key, moduleTitle(module).$1, stop: !on);
  }

  // ── the page's tabs (the reference's SupPlatform screen=modules) ──────────

  late int _tab = widget.initialTab;
  late final Set<int> _seen = {_tab};

  /// The feature catalog (GET /admin/features/catalog): the hero's counts and the emergency tab. Refreshed by the
  /// Features tab whenever its list changes.
  Map<String, dynamic>? _catalog;
  final Set<String> _killBusy = {};

  /// Bumped after an emergency switch so the Features tab reloads the same list.
  int _featGen = 0;

  /// Bumped by a refresh and by the page's other switches: the hub switches are read again.
  int _hubsGen = 0;

  List<Map<String, dynamic>> get _features => asMapList(_catalog?['items']);

  Map<String, dynamic>? _feature(String key) {
    for (final f in _features) {
      if (f['key'] == key) return f;
    }
    return null;
  }

  Future<void> _loadCatalog() async {
    final r = await orgCall(() => ApiClient().get(_kCatalog), quiet: true);
    if (!mounted || !r.ok) return;
    setState(() => _catalog = r.map);
  }

  int get _changes =>
      (_tabsDirty ? 1 : 0) + _views.entries.where((e) => !sameValues(e.value.values, _drafts[e.key] ?? const {})).length;

  void _undo() => setState(() {
        for (final e in _views.entries) {
          _drafts[e.key] = Map<String, dynamic>.from(e.value.values);
        }
        final c = _countryRow;
        _tabsDraft = c == null ? null : [...c.disabled];
        _rev++;
      });

  Future<void> _kill(_Kill k, bool stop) => _setFeature(k.key, k.title(), stop: stop, message: k.desc(), emergency: true);

  /// Hides [key] everywhere ([emergency]: typing the confirm word first), or brings it back.
  Future<void> _setFeature(String key, String name, {required bool stop, String? message, bool emergency = false}) async {
    if (_feature(key) == null || _killBusy.contains(key)) return;
    final ok = stop
        ? await showSupConfirm(
            context,
            title: supKillQuestion(name),
            message: message,
            icon: emergency ? Icons.bolt_rounded : Icons.power_settings_new_rounded,
            danger: true,
            typeWord: emergency ? 'a2d_kill_word'.tr : null,
            confirmLabel: 'a2d_kill_now'.tr,
            consequences: [
              SupConsequence('a2d_kill_c1'.tr, warn: true),
              SupConsequence('a2d_kill_c2'.tr, warn: true),
              SupConsequence('a2d_kill_c3'.tr),
            ],
          )
        : await showSupConfirm(
            context,
            title: 'a2d_kill_back_q'.tr.replaceAll('{x}', name),
            icon: Icons.play_arrow_rounded,
            confirmLabel: 'a2d_kill_back'.tr,
            consequences: [SupConsequence('a2d_kill_back_c'.tr)],
          );
    if (!ok || !mounted) return;
    setState(() => _killBusy.add(key));
    final r = await orgCall(() => ApiClient().put('$_kFeatures/${Uri.encodeComponent(key)}', body: {'hidden': stop, 'platforms': null}));
    if (!mounted) return;
    setState(() => _killBusy.remove(key));
    if (r.ok) {
      _featGen++;
      _hubsGen++;
      await _loadCatalog();
      showAppNotice(stop ? 'a2d_kill_done'.tr.replaceAll('{x}', name) : 'a2d_kill_back_done'.tr.replaceAll('{x}', name));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _features;
    final hidden = items.where((f) => f['hidden'] == true).length;
    final stopped = [for (final k in _kKills) if (_feature(k.key)?['hidden_everywhere'] == true) k].length;
    final running = [for (final m in kModuleKeys) if (_moduleOn(m) ?? _views.containsKey(m)) m].length;
    return SupPage(
      kicker: _scope == 0 || _scopeLabel.isEmpty ? 'a2_modules_kicker'.tr : '${'a2_modules_kicker'.tr} · $_scopeLabel',
      headline: 'a2_modules_head'.tr,
      line: 'a2_modules_line'.tr,
      width: AppWidth.content,
      title: t('مفاتيح الوحدات', 'Module switches'),
      onRefresh: _saving ? null : () async {
        _hubsGen++;
        await Future.wait([_load(), _loadCatalog()]);
      },
      updatedAt: _loadedAt,
      dirty: _dirty,
      actions: [
        SupSegment<int>(
          key: const ValueKey('modules.scope'),
          onHero: true,
          options: {
            0: t('المنصة كلها', 'The whole platform'),
            1: t('دولة', 'Country'),
            2: t('مؤسسة', 'Organization'),
          },
          value: _scope,
          onChanged: _pickScope,
        ),
        SupMoreButton(items: [
          SupMenuItem(
            label: 'a2d_mod_guide'.tr,
            icon: Icons.menu_book_rounded,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminFeatureGuidePage())),
          ),
        ]),
      ],
      stats: [
        AppHeroStat(
            value: _views.isEmpty
                ? '—'
                : t('${appNumber(running)} من ${appNumber(kModuleKeys.length)}',
                    '${appNumber(running)} of ${appNumber(kModuleKeys.length)}'),
            label: t('وحدات تعمل', 'modules running')),
        AppHeroStat(value: _catalog == null ? '—' : appNumber(items.length - hidden), label: 'a2d_mod_stat_shown'.tr),
        AppHeroStat(value: _catalog == null ? '—' : appNumber(hidden), label: 'a2d_mod_stat_hidden'.tr),
        AppHeroStat(
            value: _catalog == null ? '—' : appNumber(stopped),
            label: 'a2d_mod_stat_kill'.tr,
            delta: _catalog != null && stopped == 0 ? t('كل شيء طبيعي', 'All is normal') : null),
      ],
      tabs: [
        supTab('a2d_mod_tab_modules'.tr, count: _changes),
        supTab('a2d_mod_tab_features'.tr),
        supTab('a2d_mod_tab_kill'.tr, count: stopped),
        supTab('a2d_mod_tab_ai'.tr),
      ],
      tab: _tab,
      onTab: (i) => setState(() {
        _tab = i;
        _seen.add(i);
      }),
      body: SupTabStack(index: _tab, children: [
        _modulesTab(context),
        _seen.contains(1)
            ? AdminFeaturesPage(
                key: ValueKey('modules.features.$_featGen'),
                embedded: true,
                onChanged: (m) => setState(() => _catalog = m),
              )
            : const SizedBox.shrink(),
        _seen.contains(2) ? _killTab(context) : const SizedBox.shrink(),
        _seen.contains(3)
            ? ListView(padding: SupPage.bodyPadding(context, edge: true), children: [
                AiControlsSection(
                  generation: _featGen,
                  onChanged: _loadCatalog,
                  onModels: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AiModelsPage())),
                ),
              ])
            : const SizedBox.shrink(),
      ]),
    );
  }

  Widget _modulesTab(BuildContext context) {
    final children = <Widget>[?_scopeCard(context)];
    if (!_ready) {
      children.add(Padding(
        padding: const EdgeInsets.only(top: AppSpace.lg),
        child: AppEmpty(
          icon: _scopeName == 'country' ? Icons.flag_rounded : Icons.apartment_rounded,
          title: _scopeName == 'country' ? t('اختر دولة', 'Pick a country') : t('اختر مؤسسة', 'Pick an organization'),
          message: t('ثم غيّر ما يختلف فيها عن المنصة', 'Then change what differs there from the platform'),
        ),
      ));
    } else if (_loading && _views.isEmpty) {
      children.addAll([if (children.isNotEmpty) AppSpace.gapMd, const AppListSkeleton(items: 3)]);
    } else {
      final c = _countryRow;
      final cards = <Widget>[];
      for (final m in kModuleKeys) {
        final v = _views[m];
        if (v == null) {
          cards.add(AppCard(
            padding: AppSpace.card,
            child: ErrorRetry(message: '${moduleTitle(m).$1}: ${_errors[m] ?? ''}', onRetry: _load),
          ));
        } else {
          cards.add(ModuleSettingsCard(
            key: ValueKey('modules.card.$m'),
            view: v,
            draft: _drafts[m] ?? const {},
            revision: _rev,
            onChanged: (d) => setState(() => _drafts[m] = d),
            on: _moduleOn(m),
            onToggle: _saving || _killBusy.contains(_moduleFeature[m]) ? null : (v) => _toggleModule(m, v),
            links: _links(context, m),
          ));
        }
      }
      children.addAll([if (children.isNotEmpty) AppSpace.gapMd, SupGrid(min: AppWidth.reading.max, children: cards)]);
      // the hub switches are the whole platform's: they have no country or organization layer
      if (_scopeName == 'platform') {
        children.addAll([
          AppSpace.gapLg,
          HubSwitchesSection(
            key: ValueKey('modules.hubs.$_hubsGen'),
            onChanged: () {
              _featGen++;
              _loadCatalog();
            },
          ),
        ]);
      }
      if (_scopeName == 'country' && c != null && _tabsDraft != null) {
        children.addAll([
          AppSpace.gapMd,
          CountryTabsCard(
            countryName: c.name,
            disabled: _tabsDraft!,
            onChanged: (d) => setState(() => _tabsDraft = d),
          ),
        ]);
      }
    }
    return SupSaveDock(
      bar: _dirty && _ready
          ? SupSaveBar(count: _changes, busy: _saving, onUndo: _saving ? null : _undo, onSave: _saving ? null : _save)
          : null,
      // four cards at most, built at once (a lazy list would leave the country's tab switches unbuilt below a phone's
      // hero)
      child: SingleChildScrollView(
        padding: SupPage.bodyPadding(context, fab: true, edge: true),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }

  Widget _killTab(BuildContext context) {
    final cards = <Widget>[
      for (final k in _kKills)
        if (_feature(k.key) case final f?) _killCard(context, k, f),
    ];
    return ListView(padding: SupPage.bodyPadding(context, edge: true), children: [
      SupBanner(
        tone: SupBannerTone.bad,
        icon: Icons.warning_amber_rounded,
        lead: t('للطوارئ فقط.', 'For emergencies only.'),
        text: t('يسري الإيقاف فورًا على كل المستخدمين، وتختفي الخدمة من كل التطبيقات حتى تعيدها.',
            'A stop applies at once to every user, and the service disappears from every app until you bring it back.'),
      ),
      AppSpace.gapMd,
      if (_catalog == null)
        const AppListSkeleton(items: 2)
      else if (cards.isEmpty)
        AppEmpty(icon: Icons.power_settings_new_rounded, title: 'a2d_kill_none'.tr)
      else
        SupGrid(children: cards),
    ]);
  }

  Widget _killCard(BuildContext context, _Kill k, Map<String, dynamic> f) {
    final c = context.colors;
    final off = f['hidden_everywhere'] == true;
    final partly = !off && f['hidden'] == true;
    final busy = _killBusy.contains(k.key);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md - AppSpace.hair),
      decoration: BoxDecoration(
        color: off ? c.kit.error.tint : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.error.color.withValues(alpha: off ? .5 : .28), width: AppBorder.strong),
      ),
      child: Row(children: [
        SupGlyph(Icons.bolt_rounded, c.kit.error),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(k.title(), style: AppType.bodyStrong(context)),
            Text(k.desc(), style: AppType.meta(context)),
            if (off || partly) ...[
              const SizedBox(height: AppSpace.xxs),
              SupStatusDot(label: off ? 'a2d_kill_stopped'.tr : 'a2d_st_partial'.tr, tone: off ? c.kit.error : c.kit.warn),
            ],
          ]),
        ),
        AppSpace.gapSm,
        // on = stopped: the switch itself is the alarm
        AppSwitch(
          key: ValueKey('modules.kill.${k.key}'),
          value: off,
          activeColor: c.kit.error.color,
          inactiveColor: c.kit.error.color.withValues(alpha: .35),
          semanticLabel: '${'a2d_kill_stop'.tr}: ${k.title()}',
          onChanged: busy ? null : (v) => _kill(k, v),
        ),
      ]),
    );
  }
}

const _kCatalog = '/api/v1/admin/features/catalog';
const _kFeatures = '/api/v1/admin/features';

/// One emergency switch: a kill-switch key of the feature catalog with its name and what stopping it does.
class _Kill {
  const _Kill(this.key, this._name, this._desc);

  final String key;
  final String _name, _desc;

  String title() => _name.tr;
  String desc() => _desc.tr;
}

const _kKills = [
  _Kill('register', 'a2d_kill_register', 'a2d_kill_register_d'),
  _Kill('payments', 'a2d_kill_payments', 'a2d_kill_payments_d'),
  _Kill('live_sessions', 'a2d_kill_live', 'a2d_kill_live_d'),
  _Kill('chat', 'a2d_kill_chat', 'a2d_kill_chat_d'),
];

// ── one module ───────────────────────────────────────────────────────────────

/// One module (`.pl-mod`): its tile, name and line, the switch of the whole module, then one line per setting (its
/// value and where it comes from). A line opens its editor in a sheet. Over plain values; the page holds the draft.
class ModuleSettingsCard extends StatefulWidget {
  const ModuleSettingsCard({
    super.key,
    required this.view,
    required this.draft,
    required this.onChanged,
    this.revision = 0,
    this.on,
    this.onToggle,
    this.links = const [],
  });

  final ModuleView view;

  /// This scope's edited values (a key missing = inherited).
  final Map<String, dynamic> draft;
  final ValueChanged<Map<String, dynamic>> onChanged;

  /// Bumped by the page on a load / save so the number fields take the new values.
  final int revision;

  /// Whether the module itself is on at this scope; null = it has no switch here.
  final bool? on;
  final ValueChanged<bool>? onToggle;

  /// Links to the pages that manage the module's content, at the card's foot.
  final List<Widget> links;

  /// The lines shown before "all settings".
  static const int lines = 4;

  @override
  State<ModuleSettingsCard> createState() => _ModuleSettingsCardState();
}

class _ModuleSettingsCardState extends State<ModuleSettingsCard> {
  bool _all = false;

  void _edit(ModuleField f) {
    var draft = widget.draft;
    final (title, _) = moduleFieldText(widget.view.module, f.key);
    showAppSheet<void>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, set) => SupSheet(
          title: title,
          subtitle: moduleTitle(widget.view.module).$1,
          footer: [AppButton.primary(label: t('تم', 'Done'), icon: Icons.check_rounded, onPressed: () => Navigator.pop(ctx))],
          children: [
            ModuleFieldEditor(
              view: widget.view,
              draft: draft,
              field: f,
              revision: widget.revision,
              onChanged: (d) {
                set(() => draft = d);
                widget.onChanged(d);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final view = widget.view;
    final (title, desc) = moduleTitle(view.module);
    final off = widget.on == false;
    // the self-learning switch is the card's own
    final fields = [for (final f in orderedFields(view)) if (!(view.module == 'self_learning' && f.key == 'enabled')) f];
    final shown = _all ? fields : fields.take(ModuleSettingsCard.lines).toList();
    final more = fields.length > ModuleSettingsCard.lines;
    final overrides = view.scope == 'platform' ? view.overrideCount : 0;
    return Container(
      padding: const EdgeInsets.all(SupPanel.pad - AppSpace.xxs),
      decoration: BoxDecoration(
        color: off ? Color.alphaBlend(c.kit.well.withValues(alpha: .6), c.cardBg) : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.cardWide),
        border: Border.all(color: c.divider, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          SupGlyph(moduleIcon(view.module), moduleTone(context, view.module)),
          AppSpace.gapSm,
          Expanded(
            child: Opacity(
              opacity: off ? .7 : 1,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: AppType.bodyStrong(context)),
                if (desc.isNotEmpty) Text(desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ]),
            ),
          ),
          if (widget.on != null) ...[
            AppSpace.gapSm,
            AppSwitch(
              key: ValueKey('modules.on.${view.module}'),
              value: widget.on!,
              semanticLabel: title,
              onChanged: widget.onToggle,
            ),
          ],
        ]),
        AppSpace.gapSm,
        Divider(height: AppBorder.hairline, color: c.divider),
        const SizedBox(height: AppSpace.xxs),
        for (final f in shown) _line(context, f, off),
        if (more || widget.links.isNotEmpty || overrides > 0)
          Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (more)
              AppButton.ghost(
                key: ValueKey('modules.all.${view.module}'),
                size: AppButtonSize.sm,
                label: _all
                    ? t('عرض أقل', 'Show less')
                    : t('كل الإعدادات (${appNumber(fields.length)})', 'All settings (${appNumber(fields.length)})'),
                onPressed: () => setState(() => _all = !_all),
              ),
            ...widget.links,
            if (overrides > 0) SupTag(t('${appNumber(overrides)} استثناء', '${appNumber(overrides)} overrides')),
          ]),
      ]),
    );
  }

  Widget _line(BuildContext context, ModuleField f, bool off) {
    final c = context.colors;
    final view = widget.view;
    final (title, _) = moduleFieldText(view.module, f.key);
    final source = view.sourceOf(f.key, widget.draft);
    final value = moduleValueText(view.module, f, view.shown(f.key, widget.draft));
    final tag = switch (source) {
      ModuleSource.here => t('مضبوط هنا', 'Set here'),
      ModuleSource.platform => t('من المنصة', 'From the platform'),
      ModuleSource.defaults => t('الافتراضي', 'Default'),
    };
    return Semantics(
      button: true,
      label: '$title: $value. $tag',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('modules.${view.module}.${f.key}'),
        borderRadius: AppRadius.controlAll,
        onTap: () => _edit(f),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.sm),
          child: Opacity(
            opacity: off ? .75 : 1,
            child: Row(children: [
              Expanded(flex: 3, child: Text(title, style: AppType.label(context).copyWith(color: c.textMedium))),
              AppSpace.gapXs,
              Flexible(
                flex: 2,
                child: Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              ),
              AppSpace.gapXs,
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppWidth.chip - AppSpace.lg),
                child: SupTag(tag, tone: source == ModuleSource.here ? supRoleTone(context) : null),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The editor of one setting: its input with the plain explanation, where the value comes from and "use inherited".
class ModuleFieldEditor extends StatelessWidget {
  const ModuleFieldEditor({
    super.key,
    required this.view,
    required this.draft,
    required this.field,
    required this.onChanged,
    this.revision = 0,
  });

  final ModuleView view;
  final Map<String, dynamic> draft;
  final ModuleField field;
  final ValueChanged<Map<String, dynamic>> onChanged;
  final int revision;

  void _set(String key, dynamic v) => onChanged({...draft, key: v});

  void _inherit(String key) => onChanged({...draft}..remove(key));

  @override
  Widget build(BuildContext context) => _field(context, field);

  Widget _field(BuildContext context, ModuleField f) {
    final (title, help) = moduleFieldText(view.module, f.key);
    final shown = view.shown(f.key, draft);
    final source = view.sourceOf(f.key, draft);
    final id = '${view.module}.${f.key}';
    final Widget input;
    final sl = view.module == 'self_learning';
    if (sl && _slTimeKeys.contains(f.key)) {
      input = _timeField(context, f, title, help, shown);
    } else if (sl && f.key == 'interval_minutes') {
      input = _intervalField(context, f, title, help, shown);
    } else if (f.type == 'bool') {
      input = AppSwitchTile(
        key: ValueKey('modules.edit.$id'),
        title: title,
        subtitle: help.isEmpty ? null : help,
        value: shown == true,
        onChanged: (v) => _set(f.key, v),
      );
    } else if (f.type == 'int') {
      input = AppNumberField.plain(
        key: ValueKey('modules.$id.${view.scope}.${view.scopeKey}.$revision'),
        initialValue: shown is num ? shown : null,
        label: title,
        helper: help.isEmpty ? null : help,
        min: 0,
        onChanged: (v) {
          if (v != null && v >= 0) _set(f.key, v.toInt());
        },
      );
    } else {
      final choices = f.choices.isEmpty ? ['$shown'] : f.choices;
      input = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppDropdown<String>(
          key: ValueKey('modules.edit.$id'),
          value: choices.contains('$shown') ? '$shown' : null,
          decoration: InputDecoration(labelText: title),
          items: [
            for (final c in choices) DropdownMenuItem(value: c, child: Text(moduleChoiceText(view.module, f.key, c))),
          ],
          onChanged: (v) {
            if (v != null) _set(f.key, v);
          },
        ),
        if (help.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(help, style: AppType.meta(context)),
        ],
      ]);
    }
    final note = view.module == 'store' && f.key == 'review_required' && view.shown('teacher_items', draft) != true
        ? t('يسري فقط عندما يبيع المعلمون عناصرهم.', 'Applies only while teachers sell their own items.')
        : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      input,
      if (note != null) Text(note, style: AppType.meta(context)),
      const SizedBox(height: AppSpace.xxs),
      ModuleSourceLine(
        key: ValueKey('modules.$id.source'),
        source: source,
        scope: view.scope,
        inheritedText: moduleValueText(view.module, f, view.inherited(f.key)),
        onInherit: source == ModuleSource.here ? () => _inherit(f.key) : null,
      ),
    ]);
  }
}

extension on ModuleFieldEditor {
  Widget _help(BuildContext context, String help) =>
      help.isEmpty ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(top: AppSpace.xxs), child: Text(help, style: AppType.meta(context)));

  /// A time of day (minutes after midnight), shown with AppTime (12 / 24 h) and picked with the clock picker.
  Widget _timeField(BuildContext context, ModuleField f, String title, String help, dynamic shown) {
    final v = _timeOfMinutes(shown);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(title, style: AppType.bodyStrong(context))),
        const SizedBox(width: AppSpace.xs),
        AppButton.secondary(
          key: ValueKey('modules.edit.${view.module}.${f.key}'),
          label: v == null ? t('اختر الوقت', 'Pick a time') : AppTime.clockMinutes(v.hour * 60 + v.minute),
          icon: Icons.schedule_rounded,
          size: AppButtonSize.sm,
          onPressed: () async {
            final picked = await showAppTimePicker(
              context: context,
              initialTime: v ?? const TimeOfDay(hour: 8, minute: 0),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: AppTime.use24h),
                child: child!,
              ),
            );
            if (picked != null) _set(f.key, picked.hour * 60 + picked.minute);
          },
        ),
      ]),
      _help(context, help),
    ]);
  }

  /// The interval between two deliveries: a list of sensible choices (the current value kept when it is not one).
  Widget _intervalField(BuildContext context, ModuleField f, String title, String help, dynamic shown) {
    final cur = shown is num ? shown.toInt() : null;
    final choices = [...kSlIntervalChoices, if (cur != null && !kSlIntervalChoices.contains(cur)) cur]..sort();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppDropdown<int>(
        key: ValueKey('modules.edit.${view.module}.${f.key}'),
        value: cur,
        decoration: InputDecoration(labelText: title),
        items: [for (final m in choices) DropdownMenuItem(value: m, child: Text(slIntervalText(m)))],
        onChanged: (v) {
          if (v != null) _set(f.key, v);
        },
      ),
      _help(context, help),
    ]);
  }
}

/// "Set here · Use the platform's (On)" — where a value comes from, and the way back to the inherited one.
class ModuleSourceLine extends StatelessWidget {
  const ModuleSourceLine({super.key, required this.source, required this.scope, required this.inheritedText, this.onInherit});

  final ModuleSource source;
  final String scope;
  final String inheritedText;
  final VoidCallback? onInherit;

  @override
  Widget build(BuildContext context) {
    final here = switch (scope) {
      'country' => t('مضبوط لهذه الدولة', 'Set for this country'),
      'org' => t('مضبوط لهذه المؤسسة', 'Set for this organization'),
      _ => t('مضبوط للمنصة', 'Set for the platform'),
    };
    final (label, tone) = switch (source) {
      ModuleSource.here => (here, AppTone.brand),
      ModuleSource.platform => (t('من المنصة', 'From the platform'), AppTone.neutral),
      ModuleSource.defaults => (t('القيمة الافتراضية', 'The default'), AppTone.neutral),
    };
    final back = scope == 'platform' ? t('الافتراضي', 'the default') : t('المنصة', 'the platform');
    return Wrap(
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xxs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AppStatusBadge(label: label, tone: tone, dense: true),
        if (onInherit != null)
          AppButton.ghost(
            label: t('استخدم $back ($inheritedText)', 'Use $back ($inheritedText)'),
            icon: DirIcons.undo,
            size: AppButtonSize.sm,
            onPressed: onInherit,
          ),
      ],
    );
  }
}

// ── the student tabs of a country ────────────────────────────────────────────

class CountryTabsCard extends StatelessWidget {
  const CountryTabsCard({super.key, required this.countryName, required this.disabled, required this.onChanged});

  final String countryName;

  /// The country's whole switched-off list (keys outside the four tabs are kept).
  final List<String> disabled;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: AppSpace.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          SupGlyph(Icons.tab_rounded, supRoleTone(context)),
          AppSpace.gapSm,
          Expanded(child: Text(t('تبويبات الطلاب في $countryName', 'Student tabs in $countryName'), style: AppType.section(context))),
        ]),
        const SizedBox(height: AppSpace.xxs),
        Text(
          t('التبويب المتوقف يختفي عن طلاب هذه الدولة فقط. إيقافه من إدارة المنصة يخفيه في كل مكان.',
              'A tab switched off here disappears for this country\'s students only. Switching it off for the platform hides it everywhere.'),
          style: AppType.meta(context),
        ),
        AppSpace.gapSm,
        for (final k in kCountryTabKeys)
          AppSwitchTile(
            key: ValueKey('modules.tab.$k'),
            title: countryTabText(k),
            value: !disabled.contains(k),
            onChanged: (on) => onChanged(on ? [for (final d in disabled) if (d != k) d] : [...disabled, k]),
          ),
      ]),
    );
  }
}
