// Every word of the exam hall in Arabic and English (PROCTOR_PLAN §2.7, §3.3): the leave warning, the counted
// warnings, the lock reasons, the lock screen and the server's codes. `t(ar, en)` like the rest of the exams folder.
//
// The copy says "you left the exam page", never "you opened site X": a browser cannot know which site was opened.
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap, t;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show categoryLabel;
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';

/// An event kind / policy category in words (the hall's new kinds, then the existing labels).
String proctorKindLabel(String kind) => switch (kind) {
      'camera_off' => t('توقّف الكاميرا', 'Camera turned off'),
      'mic_off' => t('توقّف الميكروفون', 'Microphone turned off'),
      'other_voice' => t('صوت شخص آخر', 'Another voice'),
      'heartbeat_gap' => t('انقطع الاتصال بالخادم', 'Lost contact with the server'),
      'second_screen' => t('فيه شاشة ثانية متصلة', 'A second screen is connected'),
      'leave' => t('الخروج من صفحة الاختبار', 'Leaving the exam page'),
      // companion device (K3): written by the engine from the core's answer, counted like the other kinds
      'companion_lost' => t('انقطع اتصال هاتفك', 'Your phone lost its connection'),
      'companion_back' => t('عاد اتصال هاتفك', 'Your phone is connected again'),
      _ => categoryLabel(kind),
    };

/// The kinds the engine may count and warn on (exam_engine/models.py EVENT_KINDS minus proctoring.py NEVER_COUNTED):
/// each one has words in [proctorKindLabel], so a warning never shows a raw code (test/exams/proctor_words_test.dart).
const List<String> kProctorWarnKinds = [
  'tab_switch', 'background', 'fullscreen_exit', 'copy_paste', 'screenshot', 'other_app', 'multiple_faces', 'no_face',
  'looking_away', 'speech', 'camera_off', 'mic_off', 'other_voice', 'heartbeat_gap', 'second_screen', 'companion_lost',
];

/// [proctorKindLabel], never the raw code: a kind this app does not know yet reads as a plain proctoring warning.
String proctorWarnLabel(String kind) {
  final label = proctorKindLabel(kind);
  return label == kind ? t('تنبيه من المراقبة', 'A proctoring warning') : label;
}

/// Why the attempt is locked, in words; null when there is nothing to say.
String? proctorLockReasonText(String? reason) {
  final r = (reason ?? '').trim();
  if (r.isEmpty) return null;
  if (r == 'leave_timeout') return t('غبت عن صفحة الاختبار أكثر من المسموح', 'You stayed away from the exam page too long');
  if (r.startsWith('policy:')) {
    final cats = r.substring('policy:'.length).split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (cats.isEmpty) return t('تجاوزت حدود قواعد الاختبار', 'You went over the exam rules');
    final words = cats.map(proctorKindLabel).join(t('، ', ', '));
    return t('تجاوزت الحد المسموح: $words', 'Over the limit: $words');
  }
  final label = proctorKindLabel(r);
  return label == r ? null : label;
}

/// The lock screen's title.
String proctorLockedTitle() => t('انقفل الاختبار', 'The exam is locked');

/// The lock screen's line under the reason.
String proctorLockedBody() =>
    t('ما يقدر يفتحه من جديد إلا معلّمك. إجاباتك اللي حفظتها محفوظة.', 'Only your teacher can reopen it. Your saved answers are kept.');

/// The lock screen while the app is still asking the server (the countdown reached 0).
String proctorCheckingLock() => t('نتحقق من حالة الاختبار…', 'Checking the exam with the server…');

/// The leave warning: "You left the exam page. Return within {n} seconds or …".
String leaveWarningText(int seconds, {ProctorConsequence consequence = ProctorConsequence.lock}) {
  final n = seconds < 0 ? 0 : seconds;
  final (arThen, enThen) = switch (consequence) {
    ProctorConsequence.lock => ('وإلا سيُقفل الاختبار', 'or the exam will be locked'),
    ProctorConsequence.flag => ('وإلا بيوصل الخبر لمعلّمك', 'or your teacher will be told'),
    ProctorConsequence.warn => ('وإلا بتنسجّل عليك مخالفة', 'or it will be recorded'),
  };
  const ar = 'خرجت من صفحة الاختبار.';
  const en = 'You left the exam page.';
  return countText(
    n,
    ar0: '$ar عُد الآن $arThen',
    en0: '$en Return now $enThen',
    ar1: '$ar عُد خلال ثانية واحدة $arThen',
    ar2: '$ar عُد خلال ثانيتين $arThen',
    arFew: '$ar عُد خلال {n} ثوانٍ $arThen',
    arMany: '$ar عُد خلال {n} ثانية $arThen',
    en1: '$en Return within 1 second $enThen',
    en: '$en Return within {n} seconds $enThen',
  );
}

/// The big number of the leave overlay ("7").
String leaveSecondsText(int seconds) => countText(seconds < 0 ? 0 : seconds,
    ar1: '{n}', arFew: '{n}', en1: '{n}', en: '{n}');

/// "Warning 1 of 2".
String warnCountText(int count, int max) {
  final m = countText(max, ar1: '{n}', arFew: '{n}', en1: '{n}', en: '{n}');
  return countText(count, ar1: 'التنبيه {n} من $m', arFew: 'التنبيه {n} من $m', en1: 'Warning {n} of $m', en: 'Warning {n} of $m');
}

/// What the next one does: "1 more warning, then the exam is locked" / "The next one locks the exam".
String warnRemainText(int count, int max, {ProctorConsequence consequence = ProctorConsequence.lock}) {
  final left = max - count;
  final (arThen, enThen) = switch (consequence) {
    ProctorConsequence.lock => ('يُقفل الاختبار', 'the exam is locked'),
    ProctorConsequence.flag => ('يوصل الخبر لمعلّمك', 'your teacher is told'),
    ProctorConsequence.warn => ('تنسجّل مخالفة', 'it is recorded'),
  };
  return countText(
    left < 0 ? 0 : left,
    ar0: 'في المرة التالية $arThen',
    en0: 'Next time $enThen',
    ar1: 'بقي تنبيه واحد، وبعده $arThen',
    ar2: 'بقي تنبيهان، وبعدهما $arThen',
    arFew: 'بقيت {n} تنبيهات، وبعدها $arThen',
    arMany: 'بقي {n} تنبيهًا، وبعدها $arThen',
    en1: '1 more warning, then $enThen',
    en: '{n} more warnings, then $enThen',
  );
}

/// One counted warning in full: "Warning 1 of 2 — Looking away. 1 more warning, then the exam is locked".
String warnBannerText(String category, int count, int max, {ProctorConsequence consequence = ProctorConsequence.lock}) =>
    '${warnCountText(count, max)} — ${proctorWarnLabel(category)}. ${warnRemainText(count, max, consequence: consequence)}';

/// A field of the hall settings in words (the `field` of `policy_proctoring_range` / `_forced`).
String proctorFieldLabel(String field) => switch (field) {
      'device_check' => t('فحص الجهاز', 'Device check'),
      'camera_required' => t('الكاميرا', 'Camera'),
      'mic_required' => t('الميكروفون', 'Microphone'),
      'fullscreen' => t('ملء الشاشة', 'Full screen'),
      'leave' || 'leave.enabled' => t('قفل الخروج من الاختبار', 'Leave lock'),
      'leave.seconds' => t('مهلة العودة بالثواني', 'Seconds to return'),
      'leave.consequence' || 'look.consequence' || 'audio.consequence' => t('الإجراء عند التجاوز', 'What happens over the limit'),
      'look' || 'look.enabled' => t('النظر بعيدًا', 'Looking away'),
      'look.seconds' => t('ثواني النظر بعيدًا', 'Seconds looking away'),
      'look.max' => t('عدد مرات النظر المسموح', 'Looks allowed'),
      'look.no_face_seconds' => t('ثواني غياب الوجه', 'Seconds without a face'),
      'look.sensitivity' => t('الحساسية', 'Sensitivity'),
      'audio' || 'audio.enabled' => t('مراقبة الصوت', 'Sound watch'),
      'audio.sustain_seconds' => t('ثواني الكلام المتواصل', 'Seconds of speech'),
      'audio.max' => t('عدد مرات الكلام المسموح', 'Speech allowed'),
      'evidence' || 'evidence.photos' => t('صور الإثبات', 'Evidence photos'),
      'evidence.max_photos' => t('أقصى عدد للصور', 'Most photos'),
      'warn_each' => t('التنبيه عند كل مرة', 'Warn every time'),
      'preset' => t('مستوى المراقبة', 'Proctoring level'),
      _ => field,
    };

/// A sensor of `device_check_failed.missing` in words.
String proctorSensorLabel(String sensor) => switch (sensor) {
      'camera' => t('الكاميرا', 'the camera'),
      'mic' => t('الميكروفون', 'the microphone'),
      'face' => t('ظهور وجهك', 'your face in view'),
      'fullscreen' => t('ملء الشاشة', 'full screen'),
      _ => sensor,
    };

String _numText(dynamic v) => v == null ? '' : countText(v is num ? v.round() : int.tryParse('$v') ?? 0, ar1: '{n}', arFew: '{n}', en1: '{n}', en: '{n}');

/// The hall's server codes in words; null for a code that is not the hall's (the caller falls back to
/// `examCodeText` / `engineFailText`). [detail] is the reply's `detail` (`missing`, `field`, `min`, `max`).
String? proctorCodeText(String? code, [Map<String, dynamic>? detail]) {
  final d = asMap(detail);
  switch (code) {
    case 'leave_timeout':
      return proctorLockReasonText('leave_timeout');
    case 'device_check_required':
      return t('افحص الكاميرا والميكروفون قبل ما تبدأ الاختبار', 'Check your camera and microphone before the exam starts');
    case 'device_check_failed':
      final missing = [for (final s in (d['missing'] is List ? d['missing'] as List : const [])) proctorSensorLabel('$s')];
      if (missing.isEmpty) return t('فحص الجهاز ما كمل — جرّب مرة ثانية', 'The device check did not pass — try again');
      final list = missing.join(t(' و', ', '));
      return t('لم يكتمل فحص الجهاز: يلزم $list', 'The device check did not pass: it needs $list');
    case 'policy_proctoring_locked':
      return t('إعدادات المراقبة تحددها المنصة وما تقدر تغيّرها هنا', 'The proctoring settings are set by the platform and cannot be changed here');
    case 'policy_proctoring_range':
      final field = proctorFieldLabel('${d['field'] ?? ''}');
      final min = _numText(d['min']), max = _numText(d['max']);
      if (min.isEmpty || max.isEmpty) return t('قيمة «$field» خارج الحدود المسموحة', '"$field" is outside the allowed range');
      return t('قيمة «$field» يجب أن تكون بين $min و$max', '"$field" must be between $min and $max');
    case 'policy_proctoring_forced':
      final field = proctorFieldLabel('${d['field'] ?? ''}');
      return t('«$field» إلزامي في المنصة وما ينفع توقفه', '"$field" is required by the platform and cannot be turned off');
    case 'evidence_too_large':
      return t('الصورة أكبر من المسموح', 'The photo is too large');
    case 'bad_evidence_type':
      return t('نوع الصورة مو مقبول', 'This photo type is not accepted');
    case 'evidence_limit':
      return t('وصلت صور الإثبات للحد المسموح', 'The evidence photo limit is reached');
    case 'event_not_consented':
      return t('الإقرار اللي وافقت عليه ما يسمح بهالتسجيل', 'The accepted consent text does not allow this recording');
    case 'feature_disabled':
      return t('هالميزة موقفة حاليًا', 'This feature is switched off');
    case 'attempt_locked':
      return proctorLockedTitle();
  }
  return null;
}

// ── the capture indicator and the phone during the sitting (companion plan §3.2 steps 4–8, §3.6) ──────────────────

/// Where the camera / microphone comes from: «هذا الجهاز» / «هاتفك».
String captureSourceWord({required bool phone}) => phone ? t('هاتفك', 'your phone') : t('هذا الجهاز', 'this device');

/// The pill's camera word with its source: «الكاميرا: هاتفك» / "Camera: your phone".
String captureCameraSource({required bool phone}) => t('الكاميرا: ${captureSourceWord(phone: phone)}', 'Camera: ${captureSourceWord(phone: phone)}');

/// The pill's microphone word with its source.
String captureMicSource({required bool phone}) => t('الميكروفون: ${captureSourceWord(phone: phone)}', 'Microphone: ${captureSourceWord(phone: phone)}');

/// The pill's one short line, from the server's capture facts ([photos] / [videoOrAudio]); [known] false (an
/// older engine that sent no `capture`): a generic line that promises nothing, and points to the panel.
String capturePillLine({required bool known, required bool photos, bool videoOrAudio = false}) {
  if (!known || videoOrAudio) return t('اضغط لمعرفة ما يُحفظ', 'Tap to see what is kept');
  return photos
      ? t('لا فيديو ولا صوت · صورة عند الاشتباه فقط', 'No video, no sound · a photo only if cheating is suspected')
      : t('لا يُحفظ فيديو ولا صوت ولا صور', 'No video, sound or photo is kept');
}

/// The pill's tooltip / the panel's title.
String captureInfoTitle() => t('ما الذي نسجّله؟', 'What do we record?');

/// The phone dropped: the title of the bar.
String companionReconnectingTitle() => t('جارٍ إعادة الاتصال بهاتفك…', 'Reconnecting to your phone…');

/// The SERVER's grace left: "The drop is noted in 8 seconds".
String companionGraceText(int seconds) => countText(
      seconds < 0 ? 0 : seconds,
      ar0: 'يُسجَّل الانقطاع الآن',
      en0: 'The drop is being noted now',
      ar1: 'يُسجَّل الانقطاع بعد ثانية واحدة',
      ar2: 'يُسجَّل الانقطاع بعد ثانيتين',
      arFew: 'يُسجَّل الانقطاع بعد {n} ثوانٍ',
      arMany: 'يُسجَّل الانقطاع بعد {n} ثانية',
      en1: 'The drop is noted in 1 second',
      en: 'The drop is noted in {n} seconds',
    );

/// No number from the server yet (or it could not be reached): nothing is counted against the student here.
String companionWaitingText() =>
    t('أبقِ صفحة الهاتف مفتوحة؛ سيعود الاتصال وحده.', 'Keep the phone page open; it reconnects by itself.');

/// The grace ran out: the server noted it, the sitting goes on.
String companionPastGraceText() => t('سُجّل انقطاع هاتفك لدى معلمك. أعد فتح صفحة الهاتف ليعود الاتصال.',
    'Your teacher is told your phone dropped. Open the phone page again to reconnect.');

/// The link ended for good (battery, the page closed).
String companionEndedTitle() => t('خرج هاتفك من الاختبار', 'Your phone left the exam');

String companionEndedBody() => t('اربط هاتفًا آخر لتواصل؛ إجاباتك محفوظة.', 'Link another phone to carry on; your answers are kept.');

/// «اربط هاتفًا آخر».
String companionRePairLabel() => t('اربط هاتفًا آخر', 'Link another phone');

/// The short notice when the phone is back in time.
String companionBackText() => t('عاد الاتصال بهاتفك', 'Your phone is connected again');
