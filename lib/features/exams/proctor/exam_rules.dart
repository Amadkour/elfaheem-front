// The strict exam hall's rules page (D-2490, back docs/proctor/CONTRACT.md §7): the rules THIS exam enforces, each
// with the server's own numbers, one checkbox per rule; «ابدأ الاختبار» stays off until every rule of this device is
// ticked, and the start sends the acceptance (`rules_ack`), which the engine stores with the attempt.
//
// Pure: no widgets, no network. The rules come from `proctoring_brief.rules` of the student's list, or from the
// detail of a 428 `rules_ack_required` (an exam opened from somewhere without the brief). Rule ids:
//   fullscreen (web only) · no_leave · camera · mic · pin_screen (phones only)
// A rule id this app does not know is still shown (generic words) and still ticked: the server decides what it needs.
library;

import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap, t;

/// The Arabic / English words for [n] seconds ("20 ثانية" / "20 seconds").
String ruleSeconds(num n) {
  final whole = n.round();
  if (n != whole) {
    final s = n.toStringAsFixed(1);
    return t('$s ثانية', '$s seconds');
  }
  return countText(whole, ar1: 'ثانية واحدة', ar2: 'ثانيتين', arFew: '{n} ثوانٍ', arMany: '{n} ثانية', en1: '1 second', en: '{n} seconds');
}

/// One rule of the page.
class ExamRule {
  const ExamRule({
    required this.id,
    this.seconds,
    this.total = false,
    this.consequence = 'lock',
    this.platforms = const [],
    this.look = false,
    this.sound = false,
    this.noFaceSeconds,
    this.max,
  });

  final String id;

  /// The rule's seconds: the leave allowance (fullscreen / no_leave), the look-away (camera) or the sound (mic).
  final num? seconds;

  /// The leave seconds are the TOTAL time away of the sitting (not one stretch).
  final bool total;

  /// `lock` | `flag` | `warn`.
  final String consequence;

  /// Where it applies (`web`, `mobile`, …); empty = everywhere.
  final List<String> platforms;

  /// camera: looking away is watched; mic: sound is watched (else the sensor is only required).
  final bool look;
  final bool sound;
  final int? noFaceSeconds;

  /// Warnings before the consequence (the engine's `max`).
  final int? max;

  factory ExamRule.fromJson(dynamic json) {
    final m = asMap(json);
    num? n(String k) => m[k] is num ? m[k] as num : num.tryParse('${m[k] ?? ''}');
    return ExamRule(
      id: '${m['id'] ?? ''}',
      seconds: n('seconds'),
      total: m['total'] == true,
      consequence: '${m['consequence'] ?? 'lock'}',
      platforms: [for (final p in (m['platforms'] is List ? m['platforms'] as List : const [])) '$p'],
      look: m['look'] == true,
      sound: m['sound'] == true,
      noFaceSeconds: n('no_face_seconds')?.round(),
      max: n('max')?.round(),
    );
  }

  /// The rule is for this device: the web gets `fullscreen`, a phone `pin_screen`.
  bool appliesTo({required bool web}) {
    if (platforms.isEmpty) return true;
    return web ? platforms.contains('web') : platforms.any((p) => p == 'mobile' || p == 'android' || p == 'ios');
  }

  bool get locks => consequence == 'lock';

  String get title => switch (id) {
        'fullscreen' => t('ابقَ في وضع ملء الشاشة', 'Stay in full screen'),
        'no_leave' => t('لا تفتح تطبيقًا أو تبويبًا آخر', 'Do not open another app or tab'),
        'camera' => t('الكاميرا تعمل ووجهك ظاهر', 'Camera on, your face in view'),
        'mic' => t('الميكروفون يعمل والغرفة هادئة', 'Microphone on, a quiet room'),
        'pin_screen' => t('شاشة الهاتف مثبّتة حتى تسلّم', 'The phone screen stays pinned until you hand in'),
        _ => t('قاعدة من قواعد هذا الاختبار', 'A rule of this exam'),
      };

  /// "then the exam locks" / "your teacher is told", by [consequence].
  String get _then => locks
      ? t('يُقفَل الاختبار', 'the exam locks')
      : t('يُسجَّل ذلك ويُبلَّغ المعلم', 'it is recorded and your teacher is told');

  String get _leaveLimit {
    final s = seconds;
    if (s == null) return '';
    return total
        ? t('بعد ${ruleSeconds(s)} خارج الاختبار في مجموع كل مرات الخروج', 'after ${ruleSeconds(s)} away in total, every time added up')
        : t('بعد ${ruleSeconds(s)} متصلة خارج الاختبار', 'after ${ruleSeconds(s)} away in one go');
  }

  /// "one warning, then …" from [max].
  String get _warnings {
    final m = max ?? 0;
    if (m <= 0) return t('في أول مرة', 'the first time');
    return countText(m,
        ar1: 'بعد تنبيه واحد', ar2: 'بعد تنبيهين', arFew: 'بعد {n} تنبيهات', arMany: 'بعد {n} تنبيهًا', en1: 'after one warning', en: 'after {n} warnings');
  }

  String get detail => switch (id) {
        'fullscreen' => seconds == null
            ? t('الخروج من ملء الشاشة يُسجَّل ويُبلَّغ المعلم.', 'Leaving full screen is recorded and your teacher is told.')
            : t('إذا خرجتَ من ملء الشاشة بدأ عدٌّ تنازلي، ثم $_then $_leaveLimit.',
                'Leaving full screen starts a countdown; $_then $_leaveLimit.'),
        'no_leave' => t('الانتقال إلى تطبيق أو تبويب أو نافذة أخرى، أو إرسال التطبيق إلى الخلفية، يُحتسب خروجًا؛ $_then $_leaveLimit.',
            'Switching to another app, tab or window, or sending the app to the background, counts as leaving; $_then $_leaveLimit.'),
        'camera' => look
            ? t('النظر بعيدًا عن الشاشة ${ruleSeconds(seconds ?? 0)}${noFaceSeconds == null ? '' : '، أو غياب وجهك ${ruleSeconds(noFaceSeconds!)}'}، أو ظهور وجه آخر، مخالفة؛ $_then $_warnings.',
                'Looking away from the screen for ${ruleSeconds(seconds ?? 0)}${noFaceSeconds == null ? '' : ', your face out of view for ${ruleSeconds(noFaceSeconds!)}'}, or another face, is a breach; $_then $_warnings.')
            : t('أبقِ الكاميرا تعمل طوال الاختبار.', 'Keep the camera on for the whole exam.'),
        'mic' => sound
            ? t('الكلام أو الضجيج المتواصل ${ruleSeconds(seconds ?? 0)} مخالفة؛ $_then $_warnings. لا يُحفَظ أي صوت.',
                'Talking or noise that lasts ${ruleSeconds(seconds ?? 0)} is a breach; $_then $_warnings. No sound is kept.')
            : t('أبقِ الميكروفون يعمل طوال الاختبار. لا يُحفَظ أي صوت.', 'Keep the microphone on for the whole exam. No sound is kept.'),
        'pin_screen' => t('لا يمكنك الرجوع أو الانتقال إلى تطبيق آخر حتى تسلّم الاختبار. إذا سألك الهاتف عن تثبيت الشاشة فوافق.',
            'You cannot go back or switch to another app until you hand in. If the phone asks to pin the screen, accept.'),
        _ => t('اقرأ هذه القاعدة وأكّدها.', 'Read this rule and confirm it.'),
      };
}

/// The rules of [raw] (server maps) this device shows, in the server's order.
List<ExamRule> examRulesFor(Iterable<Map<String, dynamic>> raw, {required bool web}) =>
    [for (final m in raw) ExamRule.fromJson(m)].where((r) => r.id.isNotEmpty && r.appliesTo(web: web)).toList();

/// The ticks of the page.
class RulesTicks {
  RulesTicks(this.rules);
  final List<ExamRule> rules;
  final Set<String> _ticked = {};

  bool ticked(String id) => _ticked.contains(id);

  void toggle(String id) => _ticked.contains(id) ? _ticked.remove(id) : _ticked.add(id);

  /// How many rules are ticked (there is no "tick all": each rule is read and ticked on its own).
  int get count => rules.where((r) => _ticked.contains(r.id)).length;

  /// «ابدأ الاختبار» may be pressed.
  bool get all => rules.isNotEmpty && rules.every((r) => _ticked.contains(r.id));
}

/// The start body's part: `{rules_ack: {accepted, client_at}}`.
Map<String, dynamic> rulesAckBody(Iterable<ExamRule> rules, {DateTime? now}) => {
      'rules_ack': {
        'accepted': [for (final r in rules) r.id],
        'client_at': (now ?? DateTime.now()).toUtc().toIso8601String(),
      },
    };

/// The rules carried by a 428 `rules_ack_required` detail.
List<Map<String, dynamic>> rulesOfRefusal(Map<String, dynamic> detail) =>
    [for (final r in (detail['rules'] is List ? detail['rules'] as List : const [])) if (r is Map) asMap(r)];
