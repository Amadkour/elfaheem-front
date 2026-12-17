// lib/features/org/showcase/sc_texts.dart — bilingual texts of the Projects Showcase (D-2740..): the error codes of
// docs/backend/showcase-spec.md (merged into `orgErrorText` by the integration package), the default award names
// and the status / stage labels. The server sends its own sentence too; these are the app's. Wording: SHOWCASE_PLAN §9
// (inside an organization a course is «المقرر», never «كورس»).
library;

import '../../admin/admin_common.dart' show t;

/// Every server code of the showcase routes.
Map<String, String> scCodeTexts() => {
      'feature_disabled': t('معرض المشاريع مو متاح الحين', 'The projects showcase is not available right now'),
      'org_forbidden': t('ما عندك صلاحية لهذا الإجراء في المعرض', 'You do not have permission for this action in the showcase'),
      'project_not_found': t('المشروع مو موجود', 'The project does not exist'),
      'not_editable': t('ما تقدر تعدّل المشروع وهو بحالته الحين', 'The project cannot be edited in its current state'),
      'consent_pending': t('فيه أعضاء من الفريق للحين ما وافقوا على النشر', 'Some team members have not agreed to publication yet'),
      'cover_required': t('أضف صورة غلاف للمشروع أول', 'Add a cover image to the project first'),
      'team_required': t('أضف طالب واحد على الأقل للفريق', 'Add at least one student to the team'),
      'own_project': t('ما تقدر تبتّ في مشروع أنت من فريقه', 'You cannot decide on a project you are part of'),
      'already_decided': t('هذا المشروع انبتّ فيه من قبل', 'This project has already been decided'),
      'stale_version': t('المشروع انعدّل من مكان ثاني؛ حدّث الصفحة وجرّب مرة ثانية', 'The project was changed elsewhere; refresh and try again'),
      'award_taken': t('هذا التكريم معطى لمشروع ثاني في نفس الفترة', 'This award already belongs to another project in the same period'),
      'media_limit': t('وصلت الحد الأقصى من الملفات', 'You have reached the file limit'),
      'media_type': t('نوع الملف مو مدعوم', 'This file type is not supported'),
      'media_too_large': t('حجم الملف أكبر من المسموح', 'The file is larger than allowed'),
      'link_invalid': t('الرابط مو صحيح؛ لازم رابط يبدأ بـ https', 'The link is not valid; it must start with https'),
      'supervisor_invalid': t('المشرف اللي اخترته مو صالح', 'The chosen supervisor is not valid'),
      'member_invalid': t('واحد من أعضاء الفريق مو صالح', 'One of the team members is not valid'),
      'submit_closed': t('إضافة المشاريع مقفلة الحين', 'Submitting projects is closed right now'),
      'fields_required': t('اكتب عنوان المشروع ونبذته أول', 'Write the project title and summary first'),
      'supervisor_required': t('المؤسسة تشترط مشرف للمشروع؛ اختر المشرف أول', 'The organization requires a supervisor; choose one first'),
      'note_required': t('اكتب ملاحظة توضّح وش المطلوب', 'Write a note that explains what is needed'),
      'bad_value': t('فيه قيمة مو صالحة؛ راجعها وجرّب مرة ثانية', 'One of the values is not valid; check it and try again'),
      'not_team': t('هذا الإجراء لفريق المشروع بس', 'Only the project team can do this'),
      'not_supervisor': t('هذا الإجراء لمشرف المشروع بس', 'Only the project supervisor can do this'),
      'not_member': t('أنت مو عضو في هذي المؤسسة', 'You are not a member of this organization'),
      // B3: curation
      'not_published': t('المشروع للحين مو منشور؛ اعتمده للنشر أول', 'The project is not published yet; approve it first'),
      'highlight_not_found': t('هذا التمييز ما عاد موجود؛ حدّث الصفحة', 'This highlight no longer exists; refresh the page'),
      // B2: media storage
      'storage_unavailable': t('تخزين الملفات مو متاح الحين؛ جرّب بعد شوي', 'File storage is not available right now; try again shortly'),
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
      'rejected' => t('ما انقبل', 'Not accepted'),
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
      'rejected' => t('ما انقبل', 'Not accepted'),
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
