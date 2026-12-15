// lib/features/live/companion/companion_words.dart
//
// The words of the companion device (plan §4.1, §4.4, CONTRACT §1 and §5), Arabic and English: the state of the link,
// the connection level, why a link ended, and the server's codes. `t(ar, en)` like the rest of the live folder.
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/live/companion/companion_core.dart';
import 'package:flutter_education_app/features/live/companion/companion_health.dart';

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
