// lib/features/live/companion/companion_words.dart
//
// The words of the companion device (plan §4.1, §4.4, CONTRACT §1 and §5), Arabic and English: the state of the link,
// the connection level, why a link ended, and the server's codes. `t(ar, en)` like the rest of the live folder.
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_health.dart';
import 'package:flutter_education_app/features/live/live_room.dart' show LiveRoomKind;
import 'package:flutter_education_app/features/live/live_room_words.dart' show liveT;

String companionStatusText(CompanionStatus s) => switch (s) {
      CompanionStatus.pending => t('بانتظار الهاتف', 'Waiting for the phone'),
      CompanionStatus.scanned => t('مسح الهاتف الرمز، أكّد الرقم', 'The phone scanned the code, confirm the number'),
      CompanionStatus.approved => t('تمت الموافقة، يتصل الهاتف', 'Approved, the phone is connecting'),
      CompanionStatus.active => t('الهاتف متصل', 'The phone is connected'),
      CompanionStatus.lost => t('انقطع اتصال الهاتف', 'The phone lost its connection'),
      CompanionStatus.declined => t('رُفض الطلب على الهاتف', 'The request was declined on the phone'),
      CompanionStatus.expired => t('انتهت مهلة الرمز', 'The code expired'),
      CompanionStatus.ended => t('انتهى ربط الهاتف', 'The phone link ended'),
      CompanionStatus.none => '',
    };

String companionLinkText(CompanionLinkLevel l) => switch (l) {
      CompanionLinkLevel.good => t('الاتصال جيد', 'Connection is good'),
      CompanionLinkLevel.weak => t('الاتصال ضعيف', 'Connection is weak'),
      CompanionLinkLevel.reconnecting => t('جارٍ إعادة الاتصال', 'Reconnecting'),
      CompanionLinkLevel.lost => t('انقطع الاتصال بالهاتف', 'The phone is disconnected'),
    };

/// Why a link ended; an unknown reason reads as the plain ended text.
String companionEndReasonText(String? reason) => switch (reason) {
      'user' || 'web' || 'cancelled' => t('أنهيت ربط الهاتف', 'You ended the phone link'),
      'phone' || 'phone_left' => t('غادر الهاتف الجلسة', 'The phone left'),
      'replaced' => t('حلّ طلب أحدث محلّ هذا الطلب', 'A newer request replaced this one'),
      'removed' => t('أزال المضيف هذا الحساب من الجلسة', 'The host removed you from the session'),
      'room_ended' => t('انتهت الجلسة', 'The session ended'),
      'primary_left' => t('غادرت الجلسة من الجهاز الأول', 'You left from the first device'),
      'attempt_ended' => t('انتهى الاختبار', 'The exam ended'),
      'mismatch' => t('الرقم غير مطابق، أُنهي الربط', 'The number did not match, the link ended'),
      'expired' => t('انتهت مهلة الانتظار ولم يتصل هاتف. اطلب رمزًا جديدًا', 'No phone joined in time. Ask for a new code'),
      'lost_timeout' => t('طال انقطاع الهاتف فأُنهي الربط', 'The phone stayed disconnected too long, the link ended'),
      'hard_cap' => t('بلغ الربط حدّه الأقصى من المدة', 'The link reached its maximum duration'),
      'resume_reuse' => t('استُخدم رمز الاستئناف مرة ثانية، أُنهي الربط حفاظًا على الأمان', 'The resume code was used twice, the link ended for safety'),
      _ => t('انتهى ربط الهاتف', 'The phone link ended'),
    };

/// The text of a server code of the companion routes; null when this file has none (the caller shows the server's).
String? companionErrorText(String? code) => switch (code) {
      'feature_disabled' => t('ربط الهاتف متوقف حاليًا', 'Phone link is switched off right now'),
      'companion_not_found' => t('الرمز غير صحيح أو انتهت مهلته', 'The code is wrong or has expired'),
      'companion_expired' => t('انتهت مهلة الرمز، أنشئ رمزًا جديدًا', 'The code expired, make a new one'),
      'already_claimed' => t('مسح جهاز آخر هذا الرمز، أنشئ رمزًا جديدًا', 'Another device scanned this code, make a new one'),
      'companion_not_pending' => t('لم يعد الطلب بانتظار الرد', 'The request is no longer waiting'),
      'companion_not_scanned' => t('لم يمسح أي هاتف الرمز بعد', 'No phone has scanned the code yet'),
      'companion_not_active' => t('الهاتف غير متصل', 'The phone is not connected'),
      'not_origin_device' => t('وافق من الجهاز الذي طلب الربط فقط', 'Approve from the device that asked'),
      'not_your_request' => t('هذا الطلب ليس لحسابك', 'This request is not for your account'),
      'not_companion_device' => t('هذا الهاتف ليس الهاتف المربوط', 'This is not the linked phone'),
      'match_wrong' => t('الرقم غير مطابق، أُنهي الربط', 'The number did not match, the link ended'),
      'same_device' => t('افتح الرابط على هاتف آخر', 'Open the link on another phone'),
      'not_in_room' => t('ادخل الجلسة من هذا الجهاز أولًا', 'Join the session on this device first'),
      'participant_removed' => t('أُزلت من هذه الجلسة', 'You were removed from this session'),
      'source_not_allowed' => t('لا تملك صلاحية هذا الاستخدام في الجلسة', 'You are not allowed to do this in the session'),
      'bad_source' || 'no_sources' => t('اختر ما يفعله الهاتف: كاميرا أو ميكروفون', 'Choose what the phone does: camera or microphone'),
      'handoff_not_allowed' => t('المضيف يبقى على جهازه، لا نقل للهاتف', 'Hosts keep their own device, no move to the phone'),
      'companion_capacity' => t('الخدمة مشغولة الآن، حاول بعد قليل', 'The service is busy, try again in a moment'),
      'live_not_started' => t('لم تبدأ الجلسة بعد', 'The session has not started yet'),
      'too_many_requests' => t('محاولات كثيرة، انتظر دقيقة', 'Too many tries, wait a minute'),
      'livekit_error' => t('تعذّر فتح غرفة الاتصال، حاول مرة أخرى', 'Could not open the call room, try again'),
      'claim_invalid' => t('انتهت صلاحية هذا الربط، امسح الرمز من جديد', 'This link is no longer valid, scan the code again'),
      'resume_invalid' => t('تعذّر استئناف الربط، امسح الرمز من جديد', 'Could not resume, scan the code again'),
      'companion_ended' => t('انتهى ربط الهاتف', 'The phone link ended'),
      _ => null,
    };

// ── the choice card and the pairing sheet (K7, plan §3.1–§3.4) ──

String missingDeviceTitle(bool camera, bool mic) => camera && mic
    ? t('لم نجد كاميرا ولا ميكروفونًا في هذا الجهاز', 'We found no camera or microphone on this device')
    : camera
        ? t('لم نجد كاميرا في هذا الجهاز', 'We found no camera on this device')
        : t('لم نجد ميكروفونًا في هذا الجهاز', 'We found no microphone on this device');

String missingDeviceLead() => t('اختر أسرع طريق للمتابعة.', 'Pick the quickest way to carry on.');

String choiceUsePhoneTitle(bool camera, bool mic) => camera && mic
    ? t('ابقَ هنا واستخدم هاتفك كاميرا وميكروفونًا', 'Stay here and use your phone as camera and microphone')
    : camera
        ? t('ابقَ هنا واستخدم هاتفك كاميرا', 'Stay here and use your phone as the camera')
        : t('ابقَ هنا واستخدم هاتفك ميكروفونًا', 'Stay here and use your phone as the microphone');

String choiceUsePhoneLine() => t('امسح رمزًا بهاتفك فيعمل في ثوانٍ، وتبقى الشاشة هنا.', 'Scan a code with your phone: it works in seconds and this screen stays here.');

String choiceOpenOnPhoneTitle(bool exam) => exam ? t('افتح الاختبار على هاتفك', 'Open the exam on your phone') : t('افتح الجلسة على هاتفك', 'Open the session on your phone');

String choiceOpenOnPhoneLine() => t('تنتقل كل الجلسة إلى الهاتف ويُغلق هذا الجهاز.', 'Everything moves to your phone and this device steps aside.');

String choiceRecommended() => t('موصى به', 'Recommended');

String pairTitle(bool handoff) => handoff ? t('افتحه على هاتفك', 'Open it on your phone') : t('اربط هاتفك', 'Link your phone');

String pairScanLine() => t('امسح الرمز بكاميرا هاتفك.', 'Scan the code with your phone\'s camera.');

String pairOrType(String address) => t('أو افتح $address واكتب الرمز', 'or open $address and type the code');

String pairCodeLabel() => t('الرمز', 'Code');

String pairRingMyPhone() => t('اتصل بهاتفي', 'Call my phone');

String pairNewLink() => t('رمز جديد', 'New code');

/// The quiet line under the code: it changes by itself, so a person typing it knows why it moved. [left] null: no
/// end time known; spent: the new one is on its way.
String pairRenewLine(Duration? left) {
  if (left == null) return t('يتجدد الرمز تلقائيًا كل دقيقتين', 'The code renews by itself every 2 minutes');
  if (left <= Duration.zero) return t('جارٍ تجديد الرمز…', 'Renewing the code…');
  final s = left.inSeconds;
  final mmss = '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  return t('يتجدد الرمز تلقائيًا خلال $mmss', 'The code renews by itself in $mmss');
}

String pairScannedTitle(String? phone) => phone == null || phone.isEmpty
    ? t('مسح هاتف الرمز', 'A phone scanned the code')
    : t('مسح $phone الرمز', '$phone scanned the code');

String pairPickNumber() => t('اضغط الرقم الظاهر على هاتفك', 'Tap the number shown on your phone');

String pairNotYou() => t('ليس هاتفك؟ ألغِ وابدأ من جديد', 'Not your phone? Cancel and start again');

String pairApprovedLine() => t('تمت الموافقة، يتصل الهاتف…', 'Approved, the phone is connecting…');

String pairLostLine() => t('انقطع اتصال الهاتف. نحاول إعادته، أو اربط هاتفًا آخر.', 'The phone lost its connection. We are trying to bring it back, or link another phone.');

String pairLinkAnother() => t('اربط هاتفًا آخر', 'Link another phone');

// ── K8: the phone page v2 and the signed-out guest page (plan §3.2, §3.6, §4.2, §4.4) ─────────────────────────────

abstract final class CompanionPhoneWords {
  // the guest page: code → number → join
  static String get title => t('استخدم هاتفك', 'Use your phone');
  static String get codeTitle => t('أدخل الرمز الظاهر على جهازك الآخر', 'Enter the code shown on your other device');
  static String get codeLabel => t('الرمز المكوّن من 6 أرقام', 'The 6-digit code');
  static String get codeHint => t('مثال: 604213', 'For example: 604213');
  static String get codeWrong => t('اكتب 6 أرقام', 'Type 6 digits');
  static String get codeNext => t('متابعة', 'Continue');
  static String get noSignIn => t('لا تحتاج إلى تسجيل الدخول على هذا الهاتف.', 'You do not need to sign in on this phone.');
  static String get claiming => t('جارٍ فتح الربط…', 'Opening the link…');
  static String get resuming => t('جارٍ استئناف الربط…', 'Resuming the link…');
  static String get matchTitle => t('اختر هذا الرقم على جهازك الآخر', 'Pick this number on your other device');
  static String matchFrom(String origin) => t('ينتظر $origin أن تختار الرقم نفسه.', '$origin is waiting for you to pick the same number.');
  static String get matchWhy => t('هكذا نتأكد أن هذا الهاتف هاتفك أنت.', 'This is how we make sure this phone is yours.');
  static String secondsLeft(int s) => t('يبقى $s ث', '$s s left');
  static String get approved => t('تمت الموافقة، جارٍ الاتصال…', 'Approved, connecting…');
  static String get cancel => t('إلغاء', 'Cancel');
  static String get tryAgain => t('أدخل رمزًا آخر', 'Enter another code');
  static String get failedTitle => t('تعذّر ربط الهاتف', 'Could not link the phone');
  static String get network => t('تعذّر الوصول إلى الخادم. تحقّق من الإنترنت وحاول مرة أخرى.', 'Could not reach the server. Check the internet and try again.');
  static String get handoffLater =>
      t('فتح الاختبار أو الاجتماع على هذا الهاتف يحتاج إلى تحديث قادم. استخدم الهاتف كاميرا أو ميكروفون الآن.',
          'Opening the exam or meeting on this phone needs an upcoming update. Use the phone as a camera or microphone for now.');

  // the phone page: link, ticks, dim screen, end
  static String get otherAway => t('جهازك الآخر غير متصل الآن، ننتظر عودته…', 'Your other device is offline right now, waiting for it…');
  static String get otherQuiet => t('جهازك الآخر لا يردّ، ننتظر…', 'Your other device is not answering, waiting…');
  static String get keepOpen => t('أبقِ هذه الصفحة مفتوحة والشاشة مضاءة.', 'Keep this page open and the screen on.');
  static String get placement => t('ضع الهاتف بجوار الشاشة بحيث يظهر وجهك', 'Place the phone beside the screen so your face shows');
  static String get tickCamera => t('الصورة تصل', 'Picture is sent');
  static String get tickMic => t('الميكروفون يعمل', 'Microphone works');
  static String get tickLink => t('الاتصال جيد', 'Link is good');
  static String get dimTap => t('المس الشاشة لإظهار الصفحة', 'Touch the screen to show the page');
  static String get dimSaver => t('وضع توفير البطارية', 'Battery saver');
  static String get endedTitle => t('انتهى ربط الهاتف', 'The phone link ended');
  static String get closeHint => t('يمكنك إغلاق هذه الصفحة.', 'You can close this page.');
  static String get examEnded => t('انتهى الاختبار. يمكنك إغلاق هذه الصفحة', 'The exam ended. You can close this page');
  static String get youLeft => t('أوقفت استخدام هذا الهاتف.', 'You stopped using this phone.');
  static String get stoppedOnOther => t('أوقفت استخدام الهاتف من جهازك الآخر.', 'You stopped using this phone from your other device.');
  static String get expired => t('انتهت مهلة الربط قبل اكتماله.', 'The link expired before it was completed.');
  static String get declined => t('رُفض الربط.', 'The link was declined.');
  static String get joinFailed => t('تعذّر الانضمام إلى جلستك.', 'Could not join your session.');

  // the capture chip and its panel (§3.6)
  static String get cameraOn => t('الكاميرا تعمل', 'Camera on');
  static String get micOn => t('الميكروفون يعمل', 'Mic on');
  static String get cameraOff => t('الكاميرا متوقفة', 'Camera off');
  static String get micOff => t('الميكروفون متوقف', 'Mic off');
  static String get examPhotosOn =>
      t('لا نسجّل فيديو ولا صوتًا. تُحفظ صورة واحدة عند البدء، ثم صورة فقط عند الاشتباه في مخالفة أو عند قفل الاختبار.',
          'We record no video and no sound. One photo is kept at the start, then a photo only when cheating is suspected or the exam is locked.');
  static String get examPhotosOff =>
      t('لا تُحفظ أي صورة ولا صوت ولا فيديو في هذا الاختبار. تُقرأ الكاميرا على جهازك فقط.',
          'No photo, sound or video is kept in this exam. The camera is read on your device only.');
  static String get examUnknown =>
      t('لا نسجّل إلا عند الاشتباه في غشّ أو في الحالات الحرجة. اسأل معلّمك عن التفاصيل.',
          'We only capture on suspected cheating or critical cases. Ask your teacher for the details.');
  static String get meetingLive => t('يراك ويسمعك المشاركون مباشرة. لا يُحفظ شيء.', 'The participants see and hear you live. Nothing is saved.');
  static String get meetingRecording => t('هذا الاجتماع يُسجَّل الآن.', 'This meeting is being recorded now.');
  static String get sessionRecording => t('هذه الحصة تُسجَّل الآن.', 'This session is being recorded now.');
  static String get panelTitle => t('ما الذي نسجّله؟', 'What do we record?');
  static String get panelOpen => t('اعرف ما الذي نسجّله', 'See what we record');
  static String get panelSource => t('مصدر الكاميرا', 'Camera');
  static String get panelPhone => t('هذا الهاتف', 'This phone');
  static String get panelClose => t('حسنًا', 'OK');
}

/// The end screen's sentence for a reason of CONTRACT §1, plus the phone's own `expired` / `declined`.
String companionPhoneEndText(String? reason) => switch (reason) {
      'attempt_ended' => CompanionPhoneWords.examEnded,
      'phone' => CompanionPhoneWords.youLeft,
      'web' || 'user' || 'cancelled' => CompanionPhoneWords.stoppedOnOther,
      'expired' => CompanionPhoneWords.expired,
      'declined' => CompanionPhoneWords.declined,
      'join_failed' => CompanionPhoneWords.joinFailed,
      _ => companionErrorText(reason) ?? companionEndReasonText(reason),
    };
String pairLostGiveBackLine(bool gaveBack) => gaveBack
    ? t('عاد الميكروفون والكاميرا إلى هذا الجهاز، ويعودان إلى الهاتف حين يتصل.', 'This device has its microphone and camera back; they move to the phone when it returns.')
    : t('يبقى الميكروفون والكاميرا على الهاتف ٢٠ ثانية بانتظار عودته.', 'The phone keeps the microphone and camera for 20 seconds while it comes back.');

// ── the tile and the capture chip (K9, plan §3.5, §3.6) ──

/// The tooltip of the phone mark on a person's tile.
String companionTileTip({required bool camera, required bool mic}) => camera && mic
    ? t('الكاميرا والميكروفون من الهاتف', 'Camera and microphone from the phone')
    : camera
        ? t('الكاميرا من الهاتف', 'Camera from the phone')
        : t('الميكروفون من الهاتف', 'Microphone from the phone');

/// «الكاميرا تعمل · الميكروفون يعمل»: only what is on.
String captureChipText({required bool cam, required bool mic}) => [
      if (cam) t('الكاميرا تعمل', 'Camera on'),
      if (mic) t('الميكروفون يعمل', 'Microphone on'),
    ].join(' · ');

String capturePanelTitle() => t('ما الذي نسجّله؟', 'What do we record?');

String captureCameraRow(bool on) => on ? t('الكاميرا تعمل', 'Camera on') : t('الكاميرا متوقفة', 'Camera off');

String captureMicRow(bool on) => on ? t('الميكروفون يعمل', 'Microphone on') : t('الميكروفون متوقف', 'Microphone off');

/// Where a sensor comes from.
String captureSourceText(bool phone) => phone ? t('من هاتفك', 'from your phone') : t('من هذا الجهاز', 'from this device');

/// The room's line (plan §3.6), built from its real state: recording now or not.
String captureMeetingLine({required bool recording, LiveRoomKind? kind}) => recording
    ? liveT(kind,
        ar: 'هذه الحصة تُسجَّل الآن.',
        en: 'This session is being recorded now.',
        meetingAr: 'هذا الاجتماع يُسجَّل الآن.',
        meetingEn: 'This meeting is being recorded now.')
    : t('يراك ويسمعك المشاركون مباشرة. لا يُحفظ شيء.', 'The others see and hear you live. Nothing is saved.');

/// The exam's line (plan §3.6), built from the frozen settings: [photos] is the sitting's capture of photos.
String captureExamLine({required bool photos}) => photos
    ? t('لا نسجّل فيديو ولا صوتًا. تُحفظ صورة واحدة عند البدء، ثم صورة فقط عند الاشتباه في مخالفة أو عند قفل الاختبار.',
        'We record no video and no sound. One photo is kept at the start, then a photo only when cheating is suspected or the exam locks.')
    : t('لا تُحفظ أي صورة ولا صوت ولا فيديو في هذا الاختبار. تُقرأ الكاميرا على جهازك فقط.',
        'No photo, sound or video is kept in this exam. The camera is read on your device only.');
