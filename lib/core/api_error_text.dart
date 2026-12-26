/// Bilingual text for the server's coded errors outside the organization screens (those have `orgErrorText`).
///
/// The backend answers `{detail: {code, message, ...}}`; `message` is Arabic. Every code the auth / account
/// endpoints can send gets an Arabic and an English sentence here, with the extra numbers the server attaches
/// (`retry_after_minutes`, `retry_after_seconds`, `attempts_left`). Unknown codes fall back to the server message.
library;

import '../config/app_config.dart';
import 'api_client.dart';
import 'app_time.dart';
import 'course_access.dart';
import 'plural.dart';
import '../features/courses/projects/prj_texts.dart' show courseProjectErrorText;

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// `detail` of a coded error body, or an empty map.
Map<String, dynamic> apiErrorDetail(ApiException e) {
  final d = ApiException.asMap(e.body)?['detail'];
  return d is Map ? d.map((k, v) => MapEntry('$k', v)) : const <String, dynamic>{};
}

/// How long the client should wait after a 429, when the server said so.
Duration? apiRetryAfter(ApiException e) {
  final d = apiErrorDetail(e);
  final s = int.tryParse('${d['retry_after_seconds'] ?? ''}');
  if (s != null && s > 0) return Duration(seconds: s);
  final m = int.tryParse('${d['retry_after_minutes'] ?? ''}');
  if (m != null && m > 0) return Duration(minutes: m);
  return null;
}

/// An ISO instant as UTC (no offset = UTC), or null.
DateTime? _utc(Object? v) {
  if (v is! String || v.trim().isEmpty) return null;
  final s = v.trim();
  final zoned = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false).hasMatch(s);
  return DateTime.tryParse(zoned ? s : '${s}Z')?.toUtc();
}

String _wait(Duration? d) {
  if (d == null) return '';
  if (d.inMinutes >= 1) return ' (${_t('${d.inMinutes} دقيقة', '${d.inMinutes} min')})';
  return ' (${_t('${d.inSeconds} ثانية', '${d.inSeconds} s')})';
}

/// The sentence for a 403 `feature_disabled` {feature} refusal (D-781): the Super Admin's AI controls by name, any
/// other kill-switch key in general words. Used by [apiErrorText], `orgErrorText` and the assistant's `ragCodeText`.
String featureDisabledText(String? feature) => switch (feature) {
      'exam.auto_create' => _t('إنشاء الأسئلة بالذكاء الاصطناعي متوقف حالياً من إدارة المنصة — اكتب الأسئلة بنفسك',
          'AI question generation is switched off by the platform right now — write the questions yourself'),
      'exam.auto_grade' => _t('التصحيح بالذكاء الاصطناعي متوقف حالياً — الإجابات المكتوبة محفوظة لتصححها يدوياً',
          'AI grading is switched off right now — the written answers are kept for you to mark by hand'),
      'exam.auto_correct' => _t('التصحيح التلقائي لأوراق التظليل متوقف حالياً من إدارة المنصة — لم يُحذف شيء',
          'Automatic bubble-sheet correction is switched off by the platform right now — nothing was deleted'),
      'rag.app_assistant' => _t('مساعد التطبيق متوقف حالياً من إدارة المنصة', 'The app assistant is switched off by the platform right now'),
      'rag.assistant' => _t('المساعد الذكي متوقف حالياً من إدارة المنصة', 'The AI assistant is switched off by the platform right now'),
      'rag.learning' => _t('التعلم من الملاحظات متوقف حالياً من إدارة المنصة', 'Learning from feedback is switched off by the platform right now'),
      _ => _t('هذه الميزة متوقفة حالياً من إدارة المنصة', 'This feature is switched off by the platform right now'),
    };

/// A coupon refusal (Games v3, CONTRACT §7: POST /coupons/quote and the three checkouts), null = not a coupon code.
/// [d] is the error's `detail` (`min_order`, `expected`).
String? couponErrorText(String? code, [Map<String, dynamic> d = const {}]) {
  String money(Object? v) {
    final n = v is num ? v : num.tryParse('${v ?? ''}');
    if (n == null) return '';
    return n == n.truncate() ? '${n.toInt()}' : n.toStringAsFixed(2);
  }

  switch (code) {
    case 'session_unknown':
      return _t('لم نتعرّف على جلسة هذا الجهاز. سجّل الدخول من جديد ثم أعد المحاولة.', 'We could not recognise this device\'s session. Sign in again, then retry.');
    case 'coupon_not_found':
      return _t('لا توجد قسيمة بهذا الرمز — تأكد من الأحرف', 'No coupon has this code — check the letters');
    case 'coupon_not_yours':
      return _t('هذه القسيمة لحساب آخر — القسائم شخصية', 'This coupon belongs to another account — coupons are personal');
    case 'coupon_used':
      return _t('استُخدمت هذه القسيمة من قبل — كل قسيمة تُستخدم مرة واحدة', 'This coupon was already used — each coupon works once');
    case 'coupon_expired':
      return _t('انتهت صلاحية هذه القسيمة', 'This coupon has expired');
    case 'coupon_revoked':
      return _t('أُلغيت هذه القسيمة من إدارة المنصة', 'The platform cancelled this coupon');
    case 'coupon_not_applicable':
      return _t('لا تنطبق هذه القسيمة على هذا الشراء', 'This coupon does not apply to this purchase');
    case 'coupon_locked': // a friends reward (Games v4): it opens when the invited friends join
      return _t('تُفتح هذه المكافأة بعد انضمام أصدقائك', 'This reward opens after your friends join');
    case 'challenge_not_joined': // Games v4: a challenge round needs joining first
      return _t('انضم إلى التحدي أولًا', 'Join the challenge first');
    case 'coupon_wrong_course':
      return _t('هذه المكافأة لدورة أخرى', 'This reward is for a different course');
    case 'coupon_min_order':
      final m = money(d['min_order']);
      return m.isEmpty
          ? _t('المبلغ أقل من الحد الأدنى لهذه القسيمة', 'The amount is below this coupon\'s minimum')
          : _t('تعمل هذه القسيمة على مشتريات من $m فأكثر', 'This coupon works on purchases of $m or more');
    case 'coupon_currency':
      final cur = '${d['expected'] ?? ''}'.trim();
      return cur.isEmpty
          ? _t('عملة هذه القسيمة تختلف عن عملة السعر', 'This coupon is in another currency than the price')
          : _t('هذه القسيمة تعمل بعملة $cur فقط', 'This coupon only works in $cur');
  }
  return null;
}

/// A lesson path / Nahw exercise refusal (V5 G8), null = not one of these codes. `stage_locked` is said in general
/// words: the Quran / Nahw game paths send it too.
String? lessonPathErrorText(String? code) => switch (code) {
      'stage_locked' => _t('أكمل المرحلة السابقة أولاً، ثم تفتح هذه المرحلة.', 'Finish the previous stage first, then this one opens.'),
      'nahw_bad_stage' => _t('هذه المرحلة غير معروفة. حدّث الصفحة ثم حاول مرة أخرى.', 'This stage is not known. Reload the page and try again.'),
      'nahw_bad_answers' => _t('تغيّرت تمارين هذه المرحلة. حدّث الدرس ثم أعد الحل.', 'The exercises of this stage changed. Reload the lesson and answer again.'),
      'explanation_required' => _t('اكتب شرح الإجابة: يظهر للطالب بعد كل إجابة.', 'Write the explanation of the answer: the student sees it after every answer.'),
      'nahw_bad_exercise' => _t('بيانات التمرين ناقصة أو لا تطابق نوعه', 'The exercise is incomplete or does not fit its kind'),
      _ => null,
    };

/// The learning hubs' refusals (games, Quran, grammar, packages, the private choice, "hide this question", the content
/// manager), null = not one of these codes. `d` is the error's detail.
String? hubErrorText(String? code, [Map<String, dynamic> d = const {}]) => switch (code) {
      // games
      'hub_unknown' => _t('هذا القسم غير متاح في الألعاب', 'This games section is not available'),
      'level_unknown' || 'hub_level' => _t('هذا المستوى غير متاح. اختر مستوى آخر.', 'This level is not available. Choose another one.'),
      'rounds_out_of_range' => _t('اختر عدد جولات من القائمة', 'Choose a number of rounds from the list'),
      'no_items' => _t('لا توجد أسئلة كافية هنا الآن. جرّب مستوى آخر.', 'There are not enough questions here right now. Try another level.'),
      // Quran
      'quran_hub_off' => _t('قسم القرآن مغلق في حسابك. فعّله أولاً من صفحة القرآن.', 'The Quran section is off in your account. Switch it on first from the Quran page.'),
      'quran_text_not_loaded' => _t('نص المصحف غير متاح الآن. حاول مرة أخرى لاحقاً.', 'The Quran text is not available now. Please try again later.'),
      'reciter_unknown' => _t('هذا القارئ غير متاح. اختر قارئاً آخر.', 'This reciter is not available. Choose another one.'),
      'quran_surah_not_found' || 'quran_bad_surah' => _t('اختر سورة صحيحة', 'Choose a valid surah'),
      'quran_page_not_found' => _t('صفحات المصحف من 1 إلى 604', 'The pages run from 1 to 604'),
      'quran_juz_not_found' => _t('الأجزاء من 1 إلى 30', 'The juz run from 1 to 30'),
      'quran_bad_range' => d['ayahs'] != null
          ? _t('الآيات من 1 إلى ${d['ayahs']}، والبداية قبل النهاية', 'Ayahs run from 1 to ${d['ayahs']}, and the start comes before the end')
          : d['max'] != null
              ? _t('هذا النطاق أطول من المسموح (${d['max']})', 'This range is longer than allowed (${d['max']})')
              : _t('البداية يجب أن تكون قبل النهاية', 'The start must come before the end'),
      'quran_bad_ref' => _t('هذه الآية غير موجودة', 'There is no such ayah'),
      'quran_bad_value' => _t('أحد الاختيارات غير مقبول. راجعها ثم حاول مرة أخرى.', 'One of the choices is not accepted. Check them and try again.'),
      'quran_plan_exists' => _t('لديك خطة حفظ لهذا الجزء من قبل', 'You already have a plan for this part'),
      'quran_plan_limit' => _t('بلغت أكبر عدد من الخطط. أرشف خطة لتبدأ أخرى.', 'You have as many plans as allowed. Archive one to start another.'),
      'quran_plan_done' => _t('أتممت هذه الخطة بالفعل', 'This plan is already finished'),
      'quran_plan_not_found' => _t('هذه الخطة لم تعد موجودة. حدّث الصفحة.', 'This plan is no longer there. Reload the page.'),
      'quran_no_questions' => _t('لا توجد أسئلة لهذا الاختيار بعد. احفظ آيات أكثر أو اختر نطاقاً أوسع.',
          'There are no questions for this choice yet. Memorise more ayat or choose a wider range.'),
      'quran_bad_token' || 'nahw_bad_token' => _t('لم نتعرّف على هذا الاختبار. ابدأ اختباراً جديداً.', 'We could not recognise this test. Start a new one.'),
      'quran_test_expired' || 'nahw_draw_expired' => _t('انتهى وقت هذا الاختبار. ابدأ اختباراً جديداً.', 'This test ran out of time. Start a new one.'),
      'quran_bad_answer' => _t('تعذّرت قراءة إحدى الإجابات. راجعها ثم أرسل مرة أخرى.', 'One answer could not be read. Check it and send again.'),
      // grammar
      'nahw_bad_band' => _t('اختر مرحلة دراسية من القائمة', 'Choose a school stage from the list'),
      'nahw_rule_not_found' => _t('هذه القاعدة غير متاحة', 'This rule is not available'),
      'nahw_level_locked' => _t('اجتز المستوى السابق أولاً، ثم يفتح هذا المستوى.', 'Pass the level before it first, then this one opens.'),
      'nahw_level_not_found' => _t('هذا المستوى غير متاح', 'This level is not available'),
      'nahw_lesson_not_found' => _t('هذا الدرس غير متاح', 'This lesson is not available'),
      'nahw_exercise_not_found' => _t('هذا التمرين لم يعد موجوداً', 'This exercise is no longer there'),
      'nahw_no_questions' => _t('لا توجد أسئلة كافية لهذا الاختبار بعد', 'There are not enough questions for this test yet'),
      'nahw_draw_changed' => _t('تغيّرت أسئلة هذا الاختبار. ابدأ اختباراً جديداً.', 'The questions of this test changed. Start a new one.'),
      'nahw_bad_lesson' => _t('بيانات الدرس ناقصة: راجع القاعدة والأمثلة والأخطاء الشائعة', 'The lesson is incomplete: check its rule, examples and common mistakes'),
      'nahw_bad_kind' => _t('نوع التمرين غير معروف', 'This exercise kind is not known'),
      'nahw_key_taken' => _t('هذا الرمز مستخدم من قبل. اختر رمزاً آخر.', 'This key is already used. Choose another one.'),
      // packages
      'enrol_first' => _t('احجز مقعدك أول، وبعدها تقدر تراسل المعلم.', 'Book your seat first, then you can message the teacher.'),
      'booking_only' => _t('هذي المجموعة تنحجز من صفحة الحجز', 'This group is booked from the booking page'),
      'group_full' => _t('آخر مقعد انحجز قبل شوي. اختر موعد ثاني أو اطلب ننبّهك إذا توفّر مقعد.',
          'The last seat was just taken. Choose another time, or ask to be told when a seat is free.'),
      'bad_value' => switch (d['field']) {
          'location' => _t('حدّد مكان الدرس: اكتب العنوان أو اختر المنطقة أو اتفق عليه مع الطالب', 'Set the place: write it, choose an area, or arrange it with the student'),
          'area_id' => _t('اختر منطقة من القائمة', 'Choose an area from the list'),
          'show_phone' => _t('أضف رقم جوالك لحسابك أول', 'Add your phone number to your account first'),
          _ => null,
        },
      // the private choice (`consent_required` without a version is a parent's consent, apiErrorText)
      'consent_required' when d['consent_version'] != null => _t('اقرأ نص الموافقة ووافق عليه أولاً', 'Read the consent text and agree to it first'),
      'consent_outdated' => _t('تغيّر نص الموافقة. اقرأ النص الجديد ثم احفظ مرة أخرى.', 'The consent text changed. Read the new one, then save again.'),
      'value_invalid' => _t('اختر إجابة من القائمة', 'Choose an answer from the list'),
      'guardian_account' => _t('هذا الحساب يديره ولي الأمر، فلا نطلب فيه هذا الاختيار', 'A parent manages this account, so it is not asked this'),
      'private_field' => _t('هذا الاختيار خاص بصاحب الحساب وحده', 'Only the owner of the account can see this'),
      // "hide this question"
      'report_reason_required' => _t('اختر السبب أولاً', 'Choose a reason first'),
      'report_bad_value' => _t('تعذّر إخفاء هذا السؤال. حدّث الصفحة ثم حاول مرة أخرى.', 'This question could not be hidden. Reload the page and try again.'),
      'question_not_found' => _t('هذا السؤال لم يعد موجوداً', 'This question is no longer there'),
      'too_many_reports' => _t('أخفيت أسئلة كثيرة اليوم. حاول مرة أخرى غداً.', 'You hid many questions today. Try again tomorrow.'),
      'report_not_found' => _t('هذا البلاغ لم يعد موجوداً', 'This report is no longer there'),
      'question_not_editable' => _t('هذا السؤال يُنشأ من نص المصحف، فلا يُعدَّل: أخفِه أو أبقِه', 'This question is made from the Quran text, so it cannot be edited: hide it or keep it'),
      // the content manager
      'reminder_not_found' => _t('هذا التذكير لم يعد موجوداً', 'This reminder is no longer there'),
      'note_not_found' => _t('هذه الملاحظة لم تعد موجودة', 'This note is no longer there'),
      'content_bad_value' => contentWhyText('${d['why'] ?? ''}', d),
      'content_conflict' || 'revision_conflict' => _t('حفظ شخص آخر تعديلاً في اللحظة نفسها. حدّث الصفحة ثم أعد التعديل.', 'Someone else saved at the same moment. Reload the page and make your change again.'),
      'bad_import_file' => _t('الملف غير صالح: استخدم القالب (CSV أو XLSX أو JSON) بحجم أقل من 5 ميغابايت وحتى 2000 صف',
          'This file is not valid: use the template (CSV, XLSX or JSON), under 5 MB and up to 2000 rows'),
      'revision_not_found' => _t('هذا التغيير غير موجود في السجل', 'This change is not in the history'),
      'revision_not_revertible' => _t('لا يمكن التراجع عن هذا التغيير من السجل. عدّله من صفحته.', 'This change cannot be undone from the history. Change it on its own page.'),
      'revision_nothing_to_do' => _t('المحتوى على هذه الحال بالفعل', 'The content is already like this'),
      'hub_switch_unknown' => _t('هذا المفتاح غير معروف. حدّث الصفحة.', 'This switch is not known. Reload the page.'),
      'admin_only' => _t('هذه الصفحة لمديري المنصة فقط', 'This page is for the platform admins only'),
      'permission_denied' => _t('لا تملك صلاحية تنفيذ هذا الإجراء', 'You do not have permission to do this'),
      'super_admin_only' => _t('هذا الإجراء للمدير العام فقط', 'Only the super admin can do this'),
      _ => null,
    };

/// Why a content field was refused: `content_bad_value`, and a row of an import report (`why`).
String contentWhyText(String why, [Map<String, dynamic> d = const {}]) => switch (why) {
      'empty' => _t('هذا الحقل مطلوب', 'This field is required'),
      'text' => _t('اكتب نصاً في هذا الحقل', 'Write text in this field'),
      'too_long' => d['max'] == null ? _t('النص أطول من المسموح', 'The text is too long') : _t('النص أطول من ${d['max']} حرفاً', 'The text is longer than ${d['max']} characters'),
      'out_of_range' => d['min'] == null || d['max'] == null
          ? _t('الرقم خارج المسموح', 'The number is out of range')
          : _t('اكتب رقماً من ${d['min']} إلى ${d['max']}', 'Write a number from ${d['min']} to ${d['max']}'),
      'unknown' => _t('اختر قيمة من القائمة', 'Choose a value from the list'),
      'unknown_field' => _t('عمود غير معروف. استخدم القالب.', 'Unknown column. Use the template.'),
      'duplicate' => _t('هذا موجود من قبل', 'This already exists'),
      'ref' => _t('المرجع غير موجود: راجع الآية أو الحديث أو الدرس أو القاعدة', 'The reference does not exist: check the ayah, hadith, lesson or rule'),
      'fixed' => _t('لا يمكن تغيير هذا الحقل بعد الإنشاء', 'This field cannot change after it was created'),
      'sacred_text' => _t('لا تكتب نص القرآن هنا: استخدم رقم السورة والآية', 'Do not type Quran text here: use the surah and ayah numbers'),
      'review_only' => _t('هذه الحالة تأتي من المراجعة فقط', 'Only a review sets this status'),
      'surah_only' => _t('الآيات تُحدَّد لملاحظة السورة فقط', 'Ayat can be set on a surah note only'),
      _ => _t('قيمة غير مقبولة. راجع الحقول ثم حاول مرة أخرى.', 'A value is not accepted. Check the fields and try again.'),
    };

/// A short sentence in the user's language for any [ApiException]; the server's own text when the code is unknown.
String apiErrorText(ApiException e) {
  final d = apiErrorDetail(e);
  switch (e.code) {
    case 'feature_disabled':                               // the Super Admin's kill switch, enforced by the server
      return featureDisabledText(d['feature']?.toString());
    case 'server_busy':                                    // 503 from the Exam Engine / RAG in-flight cap (D-038)
      return _t(ApiMessages.serverBusyAr, ApiMessages.serverBusyEn);
    case 'column_exists':                                  // the data lab: a linked column that is shown already
      return _t('هذا العمود موجود في الجدول', 'This column is already in the table');
    case 'entry_exam_required':                            // enrolling needs the course's entry exam passed (A7)
      return _t('اجتز اختبار القبول أولاً، ثم سجّل في الدورة.', 'Pass the course entry exam first, then enroll.');
    case 'exam_not_found':
      return _t('الاختبار غير موجود', 'The exam was not found');
    case 'proposal_not_found':                             // a meeting's proposed time that was answered meanwhile
      return _t('هذا الاقتراح لم يعد موجودًا. حدّث الصفحة.', 'This proposal is no longer there. Refresh the page.');
    case 'meeting_ended':
      return _t('انتهى هذا الاجتماع', 'This meeting has ended');
    case 'account_not_rejected':
      return _t('هذا الحساب ليس مرفوضًا، فلا حاجة لإرساله من جديد', 'This account was not refused, so there is nothing to send again');
    case 'fee_not_under_review':
      return _t('لا يوجد إيصال قيد المراجعة', 'No receipt is under review');
    case 'unknown_stage':
      return _t('مرحلة دراسية غير معروفة', 'Unknown school stage');
    case 'image_too_large':
      return _t('الصورة كبيرة جداً — اختر نسخة أصغر', 'This image is too large — choose a smaller copy');
    case 'bad_image':
      return _t('تعذّرت قراءة هذه الصورة — جرّب صورة أخرى', 'This image could not be read — try another one');
    case 'too_many_attempts':
      return _t('محاولات كثيرة — حاول مرة أخرى لاحقاً', 'Too many attempts — try again later') + _wait(apiRetryAfter(e));
    case 'otp_cooldown':
      return _t('تم إرسال رمز للتو — انتظر قليلاً قبل طلب رمز جديد', 'A code was just sent — wait a little before asking for another') +
          _wait(apiRetryAfter(e));
    case 'otp_invalid':
      final left = int.tryParse('${d['attempts_left'] ?? ''}');
      final base = _t('رمز التحقق غير صحيح', 'The verification code is wrong');
      return left == null ? base : '$base ${_t('(متبقٍ $left)', '($left left)')}';
    case 'otp_expired':
      return _t('انتهت صلاحية الرمز — اطلب رمزاً جديداً', 'The code expired — ask for a new one');
    case 'otp_locked':
      return _t('تجاوزت عدد المحاولات — اطلب رمزاً جديداً', 'Too many wrong codes — ask for a new one');
    case 'refresh_invalid':
    case 'refresh_expired':
    case 'refresh_reuse':
      return _t('انتهت الجلسة — سجّل الدخول مرة أخرى', 'Your session ended — please sign in again');
    case 'self_action':
      return _t('لا يمكنك تنفيذ هذا الإجراء على نفسك', 'You can\'t do this to your own record');
    case 'escalation':
      return _t('لا يمكنك منح أو سحب صلاحيات لا تملكها', 'You can\'t grant or remove rights you don\'t hold yourself');
    case 'org_forbidden':
      return _t('لا تملك صلاحية الوصول لهذه المؤسسة', 'You don\'t have access to this organization');
    case 'orgs_disabled':
      return _t('المؤسسات متوقفة حالياً على المنصة', 'Organizations are switched off on the platform right now');
    // booking a Quran program (D-1347): every enrol path and checkout can answer these two
    case 'quran_gender_rule':
      return d['reason'] == 'gender_unknown'
          ? _t('هذا البرنامج يشترط إن المعلم يكون من نفس جنس الطالب. أضف الجنس في ملفك الدراسي وبعدها احجز.',
              'This program needs a teacher of the student\'s gender. Add your gender in your study profile, then book.')
          : _t('هذا البرنامج يشترط إن المعلم يكون من نفس جنس الطالب. اختر معلم ثاني.',
              'This program needs a teacher of the student\'s gender. Choose another teacher.');
    case 'quran_teacher_unverified':
      return _t('المنصة ما تحققت من هذا المعلم للحين، فما تقدر تحجز معه الحين.',
          'The platform has not verified this teacher yet, so booking is not open now.');
    // Learning Hub v2 teachers and packages (D-1620 .., CONTRACT.md §1 / §2)
    case 'no_profile':
      return _t('لم تنشئ ملفك كمعلم بعد', 'You have not created your teacher profile yet');
    case 'profile_incomplete':
      return _t('أكمل ملفك قبل الإرسال: الاسم والجنس ومادة واحدة ونبذة ومستند واحد على الأقل.',
          'Complete your profile before sending it: name, gender, one subject, an introduction and at least one document.');
    case 'profile_locked':
      return _t('ملفك قيد المراجعة الآن، فلا يمكن تعديله حتى يُراجع.', 'Your profile is being reviewed, so it cannot be changed until the review ends.');
    case 'bad_document':
      // V5: a required document names what it takes (`accept`: pdf | jpg | png | webp)
      final accept = d['accept'] is List ? [for (final k in d['accept'] as List) '$k'.toUpperCase()] : const <String>[];
      if (accept.isNotEmpty) {
        return _t('هذا المستند يقبل: ${accept.join('، ')}. اختر ملفاً آخر.', 'This document takes: ${accept.join(', ')}. Choose another file.');
      }
      // no `accept`: the server's own sentence says what was wrong (a damaged file, a page count, ...)
      final said = '${d['message'] ?? ''}'.trim();
      if (said.isNotEmpty) return said;
      return _t('الملف ليس صورة ولا PDF صالحاً. اختر ملفاً آخر.', 'The file is not a valid image or PDF. Choose another file.');
    case 'file_too_large':
      final mb = int.tryParse('${d['max_mb'] ?? ''}') ?? 10;
      return _t('الملف أكبر من $mb ميجابايت', 'The file is larger than $mb MB');
    // V5 teacher specialties and required documents (T1)
    case 'specialty_required':
      return _t('اختر التخصص الذي يخصه هذا المستند', 'Choose the specialty this document is for');
    case 'bad_specialty':
      return _t('هذا التخصص غير معروف لهذا المستند — حدّث الصفحة', 'This specialty is not known for this document — refresh the page');
    case 'bad_specialties':
      return _t('اختر من التخصصات التي تقدم بها المعلم', 'Choose from the specialties the teacher applied with');
    case 'documents_missing':
      final missing = d['missing'] is List ? d['missing'] as List : const [];
      final names = [
        for (final m in missing)
          if (m is Map) '${(AppConfig.lang == 'ar' ? m['title_ar'] : (m['title_en'] ?? m['title_ar'])) ?? ''}'.trim(),
      ].where((x) => x.isNotEmpty).toSet();
      final base = _t('ارفع المستندات المطلوبة لتخصصاتك قبل الإرسال', 'Upload the documents your specialties require before sending');
      return names.isEmpty ? base : '$base: ${names.join(_t('، ', ', '))}';
    case 'bad_key':
      return _t('المفتاح من 2 إلى 10 حروف إنجليزية صغيرة أو أرقام أو _ ، ويبدأ بحرف', 'The key is 2 to 10 lowercase letters, digits or _, starting with a letter');
    case 'key_exists':
      return _t('يوجد تخصص بهذا المفتاح', 'A specialty with this key already exists');
    case 'bad_accept':
      return _t('أنواع الملفات المسموحة: PDF و JPG و PNG و WEBP', 'The allowed file kinds are PDF, JPG, PNG and WEBP');
    case 'not_approved':
      return _t('الباقات تنفتح بعد ما تعتمد المنصة ملفك كمعلم.', 'Packages open once the platform approves your teacher profile.');
    case 'course_full':
      return d['paid'] == true
          ? _t('وصل مبلغك بعد ما اكتملت مقاعد الدورة. فريقنا بيراجع طلبك ويحجز لك مقعد أو يرجّع لك المبلغ.',
              'Your payment arrived after the course filled up. Our team will give you a seat or refund you.')
          : _t('اكتملت مقاعد هذي الدورة', 'This course is full');
    case 'package_full':
      // a request to a package that filled meanwhile (D-2939): nothing was sent
      if (d['request'] == true || d['requested'] == true || d['stage'] == 'request') return 'pkb_err_full_request'.tr;
      return _t('اكتملت مقاعد هذي الباقة', 'This package is full');
    case 'times_locked': // the weekly times of a booking that is accepted or paid can't change any more
      return 'pkb_err_times_locked'.tr;
    case 'paused_by_admin': // the platform paused this package: nothing new is booked or paid
      return 'pkb_err_paused'.tr;
    // seats by request (server 0227, lib/features/courses/seats/)
    case 'seat_mode_full':
      return switch (d['mode']) {
        'in_person' => _t('اكتملت المقاعد الحضورية في هذي الدورة', 'The in-person seats of this course are full'),
        'home' => _t('اكتملت مقاعد الزيارات المنزلية في هذي الدورة', 'The home-visit seats of this course are full'),
        _ => _t('اكتملت مقاعد الدراسة عن بعد في هذي الدورة', 'The remote seats of this course are full'),
      };
    case 'contact_required': // a home visit needs the student's details (name, phone, address)
      return _t('اكتب الاسم ورقم الجوال والعنوان عشان يقدر المعلم يزورك', 'Enter your name, phone and address so the teacher can visit you');
    case 'contact_invalid':
      return d['field'] == 'phone'
          ? _t('رقم الجوال مو صحيح', 'The phone number is not valid')
          : _t('بيانات التواصل مو صحيحة. راجع المنطقة والعنوان.', 'The contact details are not valid. Check the area and the address.');
    case 'contact_not_needed':
      return _t('هذا الحجز مو زيارة منزلية، فما فيه بيانات تتعدّل', 'This booking is not a home visit, so there are no details to edit');
    case 'outside_area': // a home package covers one area (D-2480)
      return _t('هذي الباقة ما تشمل منطقتك', 'This package does not cover your area');
    case 'in_person_place_required':
      return _t('اختر مكان اللقاء الحضوري: المركز أو المنزل', 'Choose where the in-person class happens: the centre or the home');
    case 'in_person_place_invalid':
      return _t('مكان اللقاء الحضوري مو صحيح', 'The in-person place is not valid');
    case 'price_invalid':
      return _t('السعر مو صحيح. اكتب رقم ما يقل عن صفر.', 'The price is not valid. Enter a number of zero or more.');
    case 'seat_request_required':
      return _t('الانضمام لهذي الدورة يكون بطلب يقبله المعلم أول. أرسل طلبك من صفحة الدورة.',
          'This course is joined by a request the teacher accepts first. Send yours from the course page.');
    case 'seat_request_exists':
      return _t('عندك طلب قائم لهذي الدورة', 'You already have a request for this course');
    case 'seat_request_closed':
      return _t('حالة هذا الطلب تغيّرت. حدّثنا القائمة.', 'This request was already answered. The list was refreshed.');
    case 'seat_request_not_found':
      return _t('الطلب مو موجود', 'The request was not found');
    case 'seat_requests_off':
      return _t('هذي الدورة ما تستقبل طلبات مقاعد', 'This course takes no seat requests');
    case 'seat_mode_not_offered':
      return _t('هذي الطريقة مو متاحة في هذي الدورة', 'This course does not offer that way of attending');
    case 'capacity_below_accepted':
      final n = int.tryParse('${d['accepted'] ?? ''}');
      return n == null
          ? _t('ما يصير عدد المقاعد يقل عن عدد الطلاب المقبولين', 'The seats cannot go below the students already accepted')
          : _t('قبلت $n من الطلاب، وما يصير عدد المقاعد يقل عن كذا',
              'You already accepted $n students; the seats cannot go below that');
    case 'capacity_in_person_required':
      return _t('حدّد عدد المقاعد الحضورية', 'Set the number of in-person seats');
    case 'capacity_invalid':
      return _t('عدد المقاعد لازم يكون أكبر من صفر', 'The number of seats must be a positive number');
    case 'seat_already_enrolled':
      return _t('أنت منضم لهذي الدورة من قبل', 'You are already in this course');
    case 'seat_hold_limit':
      return _t('حجزت مقعد في هذي الباقة كم مرة بدون ما تكمّل الدفع. ما انخصم منك شي، وتقدر تحجز مرة ثانية بعد ما تخلص المهلة.',
          'You held a seat in this package several times without paying. You were not charged, and you can book again when the wait is over.');
    case 'package_locked':
      return _t('فيه طلاب انضموا لهذي الباقة، فما يتغير عدد الحصص ولا الجدول ولا تاريخ البدء.',
          'Students have joined this package, so the sessions, the schedule and the start date can no longer change.');
    case 'package_closed':
      return _t('انقفلت هذي الباقة', 'This package is closed');
    // courses -> packages
    case 'course_required':
      return _t('اختر الدورة اللي تتبعها الباقة', 'Choose the course this package belongs to');
    case 'course_not_found':
      return _t('ما لقينا هذي الدورة، أو مو من دوراتك', 'We could not find this course, or it is not yours');
    case 'mode_not_offered':
      return _t('هذي الدورة ما تُدرَّس بهذي الطريقة. عدّل طرق التدريس في الدورة أول.', 'This course is not taught this way. Change how the course is taught first.');
    case 'seats_required':
      return _t('اكتب عدد المقاعد (واحد على الأقل)', 'Enter the number of seats (at least one)');
    case 'seats_below_booked':
      final n = int.tryParse('${d['booked'] ?? ''}');
      return n == null
          ? _t('ما ينزل عدد المقاعد عن عدد المحجوز', 'The seats cannot go below the number booked')
          : countText(n,
              ar1: 'فيه مقعد واحد محجوز، فما ينزل العدد عنه', ar2: 'فيه مقعدين محجوزة، فما ينزل العدد عنها', arFew: 'فيه {n} مقاعد محجوزة، فما ينزل العدد عنها', arMany: 'فيه {n} مقعد محجوز، فما ينزل العدد عنها',
              en1: '1 seat is booked, so the number cannot go below that', en: '{n} seats are booked, so the number cannot go below that');
    case 'seats_not_used':
      return _t('الباقة المسجّلة ما لها مقاعد', 'A recorded package has no seats');
    case 'course_closed':
      // the enrol path (a student / parent booking: the server names the course) says booking is closed; the "reopen
      // it first" words are the teacher's, on their own package form only
      if (d['course_id'] != null || d['for'] == 'student') return 'pkb_err_course_closed'.tr;
      return _t('الدورة مغلقة. افتحها من جديد أول.', 'The course is closed. Reopen it first.');
    case 'package_has_subscribers':
      return _t('ما تنحذف باقة فيها مشتركين. أغلقها بدالها.', 'A package with subscribers cannot be deleted. Close it instead.');
    case 'package_required':
      return _t('أضف باقة مفتوحة وحدة على الأقل قبل ما تنشر الدورة', 'Add at least one open package before you publish the course');
    case 'modes_in_use':
      final n = int.tryParse('${d['packages'] ?? ''}');
      return n == null
          ? _t('باقات مفتوحة تستخدم طريقة التدريس هذي', 'Open packages use this way of teaching')
          : countText(n,
              ar1: 'باقة وحدة تستخدم طريقة التدريس هذي', ar2: 'باقتين تستخدم طريقة التدريس هذي', arFew: '{n} باقات تستخدم طريقة التدريس هذي', arMany: '{n} باقة تستخدم طريقة التدريس هذي',
              en1: '1 package uses this way of teaching', en: '{n} packages use this way of teaching');
    // V5 T4: the package review, the cover and the specialties
    case 'review_required':
      return _t('أرسل الباقة للمراجعة أول، وتنشر بعد موافقة الإدارة', 'Send the package for review first; it is published once approved');
    case 'teacher_not_approved':
      return _t('لازم ينعتمد ملفك كمعلم قبل ما ترسل الباقة للمراجعة', 'Your teacher profile must be approved before you send a package for review');
    case 'specialty_not_verified':
      return _t('هذي المادة مو من تخصصاتك المعتمدة للحين. اختر تخصص معتمد', 'This subject is not one of your verified specialties yet — choose a verified one');
    case 'already_pending':
      return _t('الباقة تنتظر المراجعة من قبل', 'The package is already waiting for review');
    case 'already_approved':
      return _t('الباقة معتمدة من قبل، وتعديلاتها تنتظر الموافقة تلقائيًا', 'The package is already approved — its changes wait for approval by themselves');
    case 'bad_file':
      final mb = int.tryParse('${d['max_mb'] ?? ''}');
      final kinds = d['accept'] is List ? (d['accept'] as List).map((x) => '$x'.toUpperCase()).join(', ') : '';
      if (kinds.isEmpty && mb == null) return _t('هذا الملف غير مقبول', 'This file is not accepted');
      return _t('ارفع ملف ${kinds.isEmpty ? '' : '$kinds '}${mb == null ? '' : 'حتى $mb ميجابايت'}'.trim(),
          'Upload a ${kinds.isEmpty ? '' : '$kinds '}file${mb == null ? '' : ' of $mb MB at most'}');
    case 'already_enrolled':
      return _t('أنت مشترك في هذي الباقة من قبل', 'You are already in this package');
    // Learning Hub v2 final review (D-1646): the rest of the teachers / packages / games / self-learning / series codes
    case 'teacher_only':
      return _t('هذه الصفحة للمعلمين فقط', 'This page is for teachers only');
    case 'students_only':
      return _t('هذا متاح للطلاب فقط', 'This is for students only');
    case 'not_owner':
      return _t('يستطيع صاحبها فقط فعل ذلك', 'Only its owner can do this');
    case 'not_pending':
      return _t('رُوجع هذا الطلب بالفعل — حدّث الصفحة', 'This was already reviewed — refresh the page');
    case 'reason_required':
      return _t('اكتب السبب أولاً', 'Write the reason first');
    // V5: the package changed after the super admin opened it (`review_submitted_at` no longer matches)
    case 'changed_since_review':
      return _t('المعلم عدّل هذي الباقة بعد ما فتحتها. حدّث الصفحة', 'The teacher changed this package since you opened it — reload');
    case 'not_enrolled':
      return _t('لست مسجلاً هنا', 'You are not enrolled here');
    case 'card_unavailable':
      return _t('بطاقة الدفع غير متاحة الآن — حاول بعد قليل', 'Card payment is not available right now — try again shortly');
    case 'gateway_error':
      return _t('تعذّر الاتصال ببوابة الدفع — لم يُخصم شيء، حاول مرة أخرى', 'The payment gateway could not be reached — nothing was charged, try again');
    case 'not_due':
      return _t('هذه الدفعة ليست بانتظار استرداد', 'This payment is not waiting for a refund');
    case 'bad_rule':
      return _t('قاعدة التكرار غير صالحة — راجع الأيام والوقت وتاريخ البدء', 'The repeat rule is not valid — check the days, the time and the start date');
    case 'no_occurrences':
      return _t('لا تنتج قاعدة التكرار أي موعد — غيّر الأيام أو تاريخ الانتهاء', 'The repeat rule gives no dates — change the days or the end date');
    case 'series_ended':
      return _t('انتهى هذا الاجتماع المتكرر، فلا يمكن تعديله', 'This repeating meeting has ended, so it cannot change');
    case 'series_not_found':
      return _t('هذا الاجتماع المتكرر غير موجود', 'This repeating meeting no longer exists');
    case 'occurrence_cancelled':
      return _t('أُلغي هذا الموعد بالفعل', 'This date was already cancelled');
    case 'occurrence_not_found':
      return _t('هذا الموعد ليس من مواعيد الاجتماع المتكرر', 'This date is not one of the repeating meeting\'s dates');
    case 'bad_from_date':
      return _t('لا يمكن تعديل مواعيد مضت — اختر اليوم أو بعده', 'Past dates cannot change — pick today or later');
    case 'badge_key_taken':
      return _t('هذا المعرّف مستخدم لشارة أخرى', 'Another badge already uses this key');
    case 'badge_not_found':
      return _t('هذه الشارة غير موجودة', 'This badge no longer exists');
    case 'badge_bad_key' || 'badge_bad_name' || 'badge_bad_icon' || 'badge_bad_rule':
      return _t('بيانات الشارة غير صالحة — راجع المعرّف والاسمين والأيقونة والقاعدة',
          'The badge is not valid — check the key, both names, the icon and the rule');
    case 'game_bad_engine':
      return _t('نوع اللعبة غير معروف', 'Unknown game type');
    case 'game_bad_status':
      return _t('حالة اللعبة غير صالحة', 'Not a valid game status');
    case 'game_bad_cover':
      return _t('رابط الغلاف يجب أن يبدأ بـ https://', 'The cover link must start with https://');
    case 'game_bad_order' || 'sl_bad_order':
      return _t('تعذّر حفظ الترتيب — حدّث الصفحة وحاول مرة أخرى', 'The order could not be saved — refresh and try again');
    case 'game_bad_period':
      return _t('الفترة غير صالحة', 'Not a valid period');
    case 'sl_bad_subject':
      return _t('هذه المادة غير متاحة في الدروس اليومية', 'This subject is not offered in daily lessons');
    case 'sl_bad_choice':
      return _t('اختر إجابة من الخيارات', 'Pick one of the options');
    case 'sl_bad_client_id':
      return _t('تعذّر حفظ هذه الإجابة — أجب مرة أخرى', 'This answer could not be saved — answer again');
    case 'sl_bad_item':
      final f = '${d['field'] ?? ''}';
      return _t('بيانات العنصر غير صالحة${f.isEmpty ? '' : ' ($f)'}', 'The item is not valid${f.isEmpty ? '' : ' ($f)'}');
    // the offline outbox (D-1351, D-1352): a write the server refused when it was synced
    case 'sync_stale':
      return _t('تغيّر ملفك الدراسي من جهاز آخر، فلم يُحفظ تعديلك. عرضنا أحدث نسخة — عدّل مرة أخرى.',
          'Your study profile changed on another device, so your edit was not saved. The latest copy is shown — edit it again.');
    case 'sync_too_many':
      return _t('تغييرات كثيرة في دفعة واحدة — ستُرسل على دفعات', 'Too many changes at once — they will be sent in batches');
    case 'sync_bad_since':
      return _t('تعذّرت مزامنة آخر التغييرات — حاول مرة أخرى', 'The latest changes could not be synced — try again');
    case 'sync_bad_op' || 'sync_unknown_kind' || 'sync_error':
      return _t('تعذّر حفظ أمر سجّلته دون اتصال، فحُذف من الانتظار.',
          'Something you did offline could not be saved, so it was dropped from the queue.');
    // a parent's view of a minor's games / Quran / grammar, or a link redeem (D-1311, D-1371)
    case 'consent_required':
      return hubErrorText(e.code, d) ?? _t('هذا الطالب دون السن القانونية: يلزم موافقتك كولي أمر أولاً. افتح "أبنائي" واضغط "إعطاء الموافقة".',
          'This student is under the legal age: your consent as their parent is needed first. Open My children and tap Give consent.');
    case 'program_kind_locked':
      return _t('لا يمكن التحويل من برنامج القرآن أو إليه بعد تسجيل طلاب فيه',
          'A course with students cannot change to or from a Quran program');
    // home v2: a study subject serves at least one stage (a whole stage or one of its grades)
    case 'subject_target_required':
      return _t('اختر المرحلة أو الصف الذي تخدمه المادة الدراسية', 'Pick the stage or grade this study subject serves');
    // home v2: "Add to my library"
    case 'library_item_not_found':
      return _t('هذا العنصر لم يعد متاحًا', 'This item is no longer available');
    case 'library_students_only':
      return _t('مكتبتي متاحة للطلاب فقط', 'My library is for students only');
    case 'WEAK_PASSWORD':
      return _t('كلمة المرور ضعيفة — 8 أحرف على الأقل', 'The password is too weak — at least 8 characters');
    case 'PHONE_TAKEN':
      return _t('رقم الجوال مستخدم في حساب ثاني', 'This phone number is already used by another account');
    // the super admin's accounts and message tests, and a complaint's hand-over (2026-12)
    case 'email_not_configured':
      return _t('إرسال البريد غير مُعدّ على الخادم', 'E-mail sending is not set up on the server');
    case 'password_required':
      return _t('كلمة المرور مطلوبة', 'A password is needed');
    case 'invite_not_sent':
      return _t('تعذّر إرسال رسالة الدعوة، حاول مرة أخرى', 'The invitation could not be sent, try again');
    case 'channel_not_configured':
      return _t('هذه القناة غير مُعدّة على الخادم', 'This channel is not set up on the server');
    case 'bad_receiver':
      return _t('المستلم غير صالح لهذه القناة', 'This receiver does not fit the channel');
    case 'test_not_sent':
      return _t('لم يقبل مزوّد الخدمة الرسالة', 'The provider did not accept the message');
    case 'bad_assignee':
      return _t('تُسند الشكوى إلى مدير نشط فقط', 'A complaint can only be given to an active admin');
    case 'REAUTH_REQUIRED':
      return _t('أدخل كلمة المرور الحالية للمتابعة', 'Enter your current password to continue');
    case 'INVALID_CREDENTIALS':                            // 401 from POST /auth/login (QA M1): no such account OR wrong password
      return _t('بيانات الدخول أو كلمة المرور غير صحيحة', 'Incorrect login or password');
    case 'TEMP_PASSWORD_EXPIRED':
      return _t('انتهت صلاحية كلمة المرور المؤقتة — اطلب بيانات دخول جديدة من مؤسستك',
          'Your temporary password has expired — ask your organization for new login details');
    case 'SELF_SERVICE_RESET':
      return _t('هذا الحساب يدير كلمة مروره بنفسه — يستطيع صاحبه استخدام "نسيت كلمة المرور"',
          'This account manages its own password — its owner can use "Forgot password"');
    case 'LOGIN_EMAIL_ONLY':
      return _t('سجّل الدخول بالبريد الإلكتروني', 'Please sign in with your e-mail');
    case 'LOGIN_PHONE_ONLY':
      return _t('سجّل الدخول برقم الجوال', 'Please sign in with your phone number');
    case 'LOGIN_USERNAME_DISABLED':
      return _t('الدخول باسم المستخدم مو متاح الحين. استخدم بريدك أو رقم جوالك',
          'Signing in with a username is off right now — use your e-mail or phone');
    case 'USERNAME_TAKEN':
      return _t('اسم المستخدم محجوز لشخص آخر — جرّب أحد الاقتراحات', 'That username is taken — try one of the suggestions');
    case 'USERNAME_RESERVED':
      return _t('اسم المستخدم هذا محجوز للمنصة — اختر اسماً آخر', 'That username is reserved — pick another one');
    case 'USERNAME_CHANGE_TOO_SOON':                       // 429 from PUT /auth/me (D-071 v2): `retry_at` ISO-UTC
      final at = _utc(d['retry_at']);
      return at == null
          ? _t('غيّرت اسم المستخدم مؤخراً — يمكنك تغييره مرة أخرى لاحقاً، ويمكنك حذفه الآن',
              'You changed your username recently — you can change it again later, or remove it now')
          : _t('غيّرت اسم المستخدم مؤخراً — يمكنك تغييره مرة أخرى في ${AppTime.date(at)}',
              'You changed your username recently — you can change it again on ${AppTime.date(at)}');
    case 'course_access_denied':                           // 403 on a course's content (D-210): reason, expires_at
    case 'SUBSCRIPTION_REQUIRED':                          // 402 org_subscription_required
      return accessDeniedText(e) ?? e.message;
    case 'USERNAME_INVALID':
      return d['message'] is String && AppConfig.lang == 'ar'
          ? d['message'] as String
          : _t('اسم المستخدم غير صالح', 'That username isn\'t valid');
  }
  final coupon = couponErrorText(e.code, d);
  if (coupon != null) return coupon;
  final path = lessonPathErrorText(e.code);
  if (path != null) return path;
  final hub = hubErrorText(e.code, d);
  if (hub != null) return hub;
  final project = courseProjectErrorText(e);
  if (project != null) return project;
  if (e.type == ApiErrorType.rateLimited) {
    return _t('طلبات كثيرة — انتظر قليلاً ثم حاول مجدداً', 'Too many requests — wait a moment and try again') + _wait(apiRetryAfter(e));
  }
  return e.message;
}
