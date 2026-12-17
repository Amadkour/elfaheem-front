// lib/features/org/showcase/sc_texts.dart — bilingual texts of the Projects Showcase (D-2740..): the error codes of
// docs/backend/showcase-spec.md (merged into `orgErrorText` by the integration package), the default award names
// and the status / stage labels. The server sends its own sentence too; these are the app's. Wording: SHOWCASE_PLAN §9
// (inside an organization a course is «المقرر», never «كورس»).
library;

import '../../admin/admin_common.dart' show t;

/// Every server code of the showcase routes.
Map<String, String> scCodeTexts() => {
      'feature_disabled': t('معرض المشاريع غير متاح حاليًا', 'The projects showcase is not available right now'),
      'org_forbidden': t('لا تملك صلاحية لهذا الإجراء في المعرض', 'You do not have permission for this action in the showcase'),
      'project_not_found': t('المشروع غير موجود', 'The project does not exist'),
      'not_editable': t('لا يمكن تعديل المشروع في حالته الحالية', 'The project cannot be edited in its current state'),
      'consent_pending': t('ما زال أعضاء من الفريق لم يوافقوا على النشر', 'Some team members have not agreed to publication yet'),
      'cover_required': t('أضف صورة غلاف للمشروع أولًا', 'Add a cover image to the project first'),
      'team_required': t('أضف طالبًا واحدًا على الأقل إلى الفريق', 'Add at least one student to the team'),
      'own_project': t('لا يمكنك البت في مشروع أنت من فريقه', 'You cannot decide on a project you are part of'),
      'already_decided': t('سبق البت في هذا المشروع', 'This project has already been decided'),
      'stale_version': t('عُدّل المشروع من جهة أخرى؛ حدّث الصفحة وأعد المحاولة', 'The project was changed elsewhere; refresh and try again'),
      'award_taken': t('هذا التكريم ممنوح لمشروع آخر في الفترة نفسها', 'This award already belongs to another project in the same period'),
      'media_limit': t('بلغت الحد الأقصى من الملفات', 'You have reached the file limit'),
      'media_type': t('نوع الملف غير مدعوم', 'This file type is not supported'),
      'media_too_large': t('حجم الملف أكبر من المسموح', 'The file is larger than allowed'),
      'link_invalid': t('الرابط غير صحيح؛ يلزم رابط يبدأ بـ https', 'The link is not valid; it must start with https'),
      'supervisor_invalid': t('المشرف المختار غير صالح', 'The chosen supervisor is not valid'),
      'member_invalid': t('أحد أعضاء الفريق غير صالح', 'One of the team members is not valid'),
      'submit_closed': t('باب إضافة المشاريع مغلق حاليًا', 'Submitting projects is closed right now'),
      'fields_required': t('اكتب عنوان المشروع ونبذته أولًا', 'Write the project title and summary first'),
      'supervisor_required': t('تشترط المؤسسة مشرفًا للمشروع؛ اختر المشرف أولًا', 'The organization requires a supervisor; choose one first'),
      'note_required': t('اكتب ملاحظة توضّح المطلوب', 'Write a note that explains what is needed'),
      'bad_value': t('إحدى القيم غير صالحة؛ راجعها وأعد المحاولة', 'One of the values is not valid; check it and try again'),
      'not_team': t('هذا الإجراء لفريق المشروع فقط', 'Only the project team can do this'),
      'not_supervisor': t('هذا الإجراء لمشرف المشروع فقط', 'Only the project supervisor can do this'),
      'not_member': t('لست عضوًا في هذه المؤسسة', 'You are not a member of this organization'),
      // B3: curation
      'not_published': t('المشروع غير منشور بعد؛ اعتمده للنشر أولًا', 'The project is not published yet; approve it first'),
      'highlight_not_found': t('هذا التمييز لم يعد موجودًا؛ حدّث الصفحة', 'This highlight no longer exists; refresh the page'),
      // B2: media storage
      'storage_unavailable': t('تخزين الملفات غير متاح الآن؛ حاول بعد قليل', 'File storage is not available right now; try again shortly'),
    };

/// The default award names (the organization edits them in the settings; the server then sends `label_ar` / `label_en`).
Map<String, String> scDefaultAwardLabels() => {
      'best_of_year': t('مشروع العام', 'Project of the year'),
      'first': t('المركز الأول', 'First place'),
      'second': t('المركز الثاني', 'Second place'),
      'third': t('المركز الثالث', 'Third place'),
      'innovation': t('الأكثر ابتكارًا', 'Most innovative'),
      'impact': t('أثر مجتمعي', 'Community impact'),
      'mention': t('تنويه خاص', 'Special mention'),
    };

/// An award's name: the organization's own label when it sent one, else the default, else the key itself.
String scAwardLabel(String key, {String? labelAr, String? labelEn, String? lang}) {
  final custom = (lang ?? t('ar', 'en')) == 'ar' ? labelAr : labelEn;
  if (custom != null && custom.trim().isNotEmpty) return custom.trim();
  return scDefaultAwardLabels()[key] ?? key;
}

/// A project's status. [stage] (`supervisor` / `curator`) only matters while it is `submitted`.
String scStatusLabel(String status, {String? stage}) => switch (status) {
      'draft' => t('مسودة', 'Draft'),
      'submitted' => stage == 'supervisor'
          ? t('لدى المشرف', 'With the supervisor')
          : stage == 'curator'
              ? t('لدى القسم', 'With the department')
              : t('قيد المراجعة', 'Under review'),
      'changes' => t('مطلوب تعديل', 'Changes requested'),
      'approved' => t('منشور', 'Published'),
      'rejected' => t('لم يُقبل', 'Not accepted'),
      'archived' => t('مؤرشف', 'Archived'),
      _ => status,
    };

/// The word on a featured ribbon.
String scFeaturedLabel() => t('مميّز', 'Featured');

/// A member's consent state.
String scConsentLabel(String consent) => switch (consent) {
      'accepted' => t('وافق على النشر', 'Agreed to publication'),
      'declined' => t('رفض النشر', 'Declined publication'),
      _ => t('بانتظار الموافقة', 'Waiting for agreement'),
    };

/// A timeline event of the project (team and curators only).
String scEventLabel(String kind) => switch (kind) {
      'created' => t('أُنشئ المشروع', 'Project created'),
      'submitted' => t('أُرسل للمراجعة', 'Sent for review'),
      'endorsed' => t('اعتمده المشرف', 'Endorsed by the supervisor'),
      'changes' => t('طُلب تعديل', 'Changes requested'),
      'approved' => t('اعتُمد للنشر', 'Approved for publication'),
      'rejected' => t('لم يُقبل', 'Not accepted'),
      'featured' => t('مُيّز في الواجهة', 'Featured'),
      'unfeatured' => t('أُزيل من الواجهة', 'Removed from the front'),
      'recommended' => t('رُشّح للكلية', 'Recommended to the faculty'),
      'archived' => t('أُرشف', 'Archived'),
      'consent_withdrawn' => t('سُحبت موافقة', 'A consent was withdrawn'),
      _ => kind,
    };

/// A link kind of the project page.
String scLinkKindLabel(String kind) => switch (kind) {
      'repo' => t('الشيفرة المصدرية', 'Source code'),
      'demo' => t('عرض تجريبي', 'Live demo'),
      'video' => t('فيديو', 'Video'),
      'design' => t('التصميم', 'Design'),
      _ => t('رابط', 'Link'),
    };
