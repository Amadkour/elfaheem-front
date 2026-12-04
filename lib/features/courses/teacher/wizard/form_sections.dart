// features/courses/teacher/wizard/form_sections.dart — the sections of the course form as widgets of their own (they
// were inline in course_form_screen.dart's build). Each reads the [CourseFormDraft] and the scoped
// [CourseFormProvider]; a callback hands back what only the screen can do (submit, remove the cover, open the editor).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart' show EduGeoLabels;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_setup_views.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_editor.dart' show RoadmapLevelChips, RoadmapTagsInput;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_tab.dart' show roadmapAllowedHere;
import 'package:flutter_education_app/features/courses/teacher/component/next_courses_field.dart';
import 'package:flutter_education_app/features/courses/teacher/component/recommended_courses_field.dart';
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/course_privacy_card.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/course_form_draft.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_kit.dart' show WzOption, WzUnitField;
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart' show quranOff;
import 'package:flutter_education_app/utils/widget/primary_menue.dart';
import 'package:flutter_education_app/utils/widget/text_field.dart';
import 'package:provider/provider.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// A field's label: the name, and a quiet "optional" after it.
class _Label extends StatelessWidget {
  const _Label(this.text, {this.optional = false});

  final String text;
  final bool optional;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xs),
        child: ExcludeSemantics(
          child: Text.rich(
            TextSpan(text: text, children: [
              if (optional) TextSpan(text: '  ${'t1_wz_optional_word'.tr}', style: AppType.meta(context)),
            ]),
            style: AppType.label(context).copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      );
}

/// Two fields side by side from [from] px, one under the other below it.
class _Pair extends StatelessWidget {
  const _Pair({required this.first, required this.second});

  final Widget first, second;

  /// The narrowest box that takes the two side by side.
  static const double from = 560;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < from) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [first, const SizedBox(height: AppSpace.md), second]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: first),
          const SizedBox(width: AppSpace.md),
          Expanded(child: second),
        ]);
      });
}

/// Titles and descriptions (Tea1Wizard basics: the two titles side by side on a wide card, "Write at least one
/// title." under them, then the two descriptions).
class CfBasicsFields extends StatelessWidget {
  const CfBasicsFields({super.key, required this.draft});

  final CourseFormDraft draft;

  @override
  Widget build(BuildContext context) {
    String? titleRule(String? _) =>
        (draft.titleAr.text.trim().isEmpty && draft.titleEn.text.trim().isEmpty) ? 'cf_title_required'.tr : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Pair(
        first: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Label('t1_wz_title_ar'.tr),
          MyTextField(controller: draft.titleAr, label: 't1_wz_title_ar'.tr, validator: titleRule),
        ]),
        second: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Label('t1_wz_title_en'.tr, optional: true),
          MyTextField(controller: draft.titleEn, label: 't1_wz_title_en'.tr, validator: titleRule),
        ]),
      ),
      const SizedBox(height: AppSpace.xs),
      Text('t1_wz_title_hint'.tr, style: AppType.meta(context)),
      const SizedBox(height: AppSpace.md),
      _Label('t1_wz_desc_ar'.tr),
      MyTextField(controller: draft.descAr, label: 't1_wz_desc_ar'.tr, maxLine: 4),
      const SizedBox(height: AppSpace.md),
      _Label('t1_wz_desc_en'.tr, optional: true),
      MyTextField(controller: draft.descEn, label: 't1_wz_desc_en_ph'.tr, maxLine: 4),
    ]);
  }
}

/// The course type as three radio cards (three across on a wide card) and the specialization.
class CfTypeFields extends StatelessWidget {
  const CfTypeFields({super.key, required this.draft});

  final CourseFormDraft draft;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseFormProvider>();
    final selected = (provider.selectedTeachingType?['text'] as String?) ?? 'recorded';
    final options = <(String, String, String)>[
      ('live', 't1_wz_type_live'.tr, 't1_wz_type_live_sub'.tr),
      ('recorded', 't1_wz_type_rec'.tr, 't1_wz_type_rec_sub'.tr),
      ('both', 't1_wz_type_both'.tr, 't1_wz_type_both_sub'.tr),
    ];
    Widget option((String, String, String) o) => WzOption(
          key: ValueKey('wizard.type.${o.$1}'),
          selected: selected == o.$1,
          title: o.$2,
          subtitle: o.$3,
          onTap: () => provider.onChangeTeachingType(o.$1, draft.typeCtrl),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ParentComponent(
        featureKey: 'course_form.course_type',
        child: LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < _Pair.from) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < options.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.sm), option(options[i])],
            ]);
          }
          return IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < options.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: option(options[i]))],
            ]),
          );
        }),
      ),
      const SizedBox(height: AppSpace.md),
      _Label('Specialization'.tr),
      MyPrimaryMenu(
        controller: draft.categoryCtrl,
        initValue: provider.selectedSpecialization,
        options: provider.specializations,
        haveLogo: false,
        onChange: (i) => provider.onChangeSpecialization(i, draft.categoryCtrl),
        label: 'choose_specialization'.tr,
      ),
    ]);
  }
}

/// Who it's for and where (D-1314): the program type, stages and grades, subject, delivery mode, area and address.
class CfAudienceFields extends StatelessWidget {
  const CfAudienceFields({super.key, required this.draft, this.part = CourseSetupPart.all});

  final CourseFormDraft draft;

  /// The half drawn: the wizard shows "Who is it for?" and "Where do you teach?" as two sections.
  final CourseSetupPart part;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseFormProvider>();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // the program type (D-1343), only while the Quran tab is on
      if (part != CourseSetupPart.where && !quranOff() && !provider.setupLoadFailed) ...[
        CourseProgramKindField(value: provider.programKind, locked: provider.programKindLocked, onChanged: provider.setProgramKind),
        const SizedBox(height: AppSpace.lg),
      ],
      if (provider.setupLoadFailed && part == CourseSetupPart.where)
        const SizedBox.shrink()
      else if (provider.setupLoadFailed)
        CourseSetupLoadError(onRetry: () async {
          await provider.retrySetup();
          draft.address.text = provider.address;
        })
      else
        CourseSetupSection(
          stages: provider.eduCatalog?.stages ?? const [],
          subjects: provider.eduCatalog?.subjects ?? const [],
          targets: provider.targets,
          onToggleTarget: provider.toggleTarget,
          subjectId: provider.subjectId,
          onSubject: provider.setSubject,
          deliveryMode: provider.deliveryMode,
          onDeliveryMode: provider.setDeliveryMode,
          loadAreas: provider.loadAreas,
          onArea: provider.setArea,
          area1: provider.area1,
          area2: provider.area2,
          labels: provider.eduCatalog?.geoLabels ?? const EduGeoLabels(),
          address: draft.address,
          areaMissing: provider.areaMissing,
          part: part,
        ),
    ]);
  }
}

/// Expected hours.
class CfHoursField extends StatelessWidget {
  const CfHoursField({super.key, required this.draft});

  final CourseFormDraft draft;

  @override
  Widget build(BuildContext context) =>
      AppNumberField(controller: draft.hours, label: 'expected_hours_label'.tr, min: 0, decimals: 1);
}

/// The discount: the percent (1 to 100) and how many days (empty: until the teacher stops it), side by side on a
/// wide card. "Remove the discount" sits in the section's head.
class CfDiscountFields extends StatelessWidget {
  const CfDiscountFields({super.key, required this.draft});

  final CourseFormDraft draft;

  @override
  Widget build(BuildContext context) => _Pair(
        first: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Label('t1_wz_discount_pct'.tr),
          WzUnitField(
            key: const ValueKey('wizard.discount.percent'),
            controller: draft.discountPercent,
            label: 't1_wz_discount_pct'.tr,
            unit: '%',
            decimals: true,
            validator: (v) {
              final n = double.tryParse(v ?? '');
              if (v != null && v.trim().isNotEmpty && (n == null || n <= 0 || n > 100)) {
                return 'discount_percentage_validator'.tr; // "0–100"
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpace.xxs),
          Text('t1_wz_discount_pct_hint'.tr, style: AppType.meta(context)),
        ]),
        second: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Label('t1_wz_discount_days'.tr, optional: true),
          WzUnitField(
            key: const ValueKey('wizard.discount.days'),
            controller: draft.discountDays,
            label: 't1_wz_discount_days'.tr,
            unit: 't1_wz_days_unit'.tr,
          ),
          const SizedBox(height: AppSpace.xxs),
          Text('t1_wz_discount_days_hint'.tr, style: AppType.meta(context)),
        ]),
      );
}

/// Course relations: next courses (or the Path tab's editor), level, topic words and recommended courses.
class CfRelationsFields extends StatelessWidget {
  const CfRelationsFields({super.key, required this.draft, required this.onOpenPath});

  final CourseFormDraft draft;
  final VoidCallback onOpenPath;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseFormProvider>();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('next_course_label'.tr, style: AppType.label(context)),
      const SizedBox(height: AppSpace.xxs),
      if (provider.nextCoursesInPath) ...[
        // ONE place to edit the path: the course's Path tab (D-120)
        Text(
          _t('تُحدَّد الكورسات التالية والمتطلبات السابقة في تبويب «المسار» للكورس.',
              'Next courses and prerequisites are set in the course’s Path tab.'),
          style: AppType.meta(context),
        ),
        const SizedBox(height: AppSpace.xxs),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: onOpenPath,
            style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
            icon: const Icon(Icons.route_rounded, size: 18),
            label: Text(_t('تعديل المسار', 'Edit path')),
          ),
        ),
      ] else ...[
        Text('next_course_hint'.tr, style: AppType.meta(context)),
        const SizedBox(height: AppSpace.xs),
        NextCoursesField(
          selected: provider.selectedNextCourses,
          availableOptions: provider.availableNextCourseOptions,
          onAdd: provider.addNextCourse,
          onRemoveAt: provider.removeNextCourseAt,
          onReorder: provider.moveNextCourse,
        ),
      ],
      if (roadmapAllowedHere(context) && draft.course?.org == null) ...[
        const SizedBox(height: AppSpace.lg),
        Text(_t('المستوى', 'Level'), style: AppType.label(context)),
        const SizedBox(height: AppSpace.xs),
        RoadmapLevelChips(value: provider.level, onChanged: provider.setLevel),
        const SizedBox(height: AppSpace.lg),
        Text(_t('كلمات مفتاحية', 'Topic words'), style: AppType.label(context)),
        const SizedBox(height: AppSpace.xxs),
        Text(_t('تساعد على اقتراح كورسك للطلاب المهتمين.', 'They help suggest your course to interested students.'),
            style: AppType.meta(context)),
        const SizedBox(height: AppSpace.xs),
        RoadmapTagsInput(tags: provider.tags, onAdd: provider.addTag, onRemove: provider.removeTag),
      ],
      const SizedBox(height: AppSpace.lg),
      Text('recommended_courses_label'.tr, style: AppType.label(context)),
      const SizedBox(height: AppSpace.xs),
      RecommendedCoursesField(
        options: provider.otherCourses,
        selectedIds: provider.selectedRecommendedCourseIds,
        onToggle: provider.toggleRecommendedCourse,
      ),
    ]);
  }
}

/// The public / private switch and its six-digit code.
class CfPrivacyField extends StatelessWidget {
  const CfPrivacyField({super.key, required this.draft});

  final CourseFormDraft draft;

  @override
  Widget build(BuildContext context) => CoursePrivacyCard(
        isPrivate: draft.isPrivate,
        codeCtrl: draft.accessCode,
        courseId: draft.course?.id,
        // edit → loads the current code
        onChanged: (v) {
          draft.isPrivate = v;
          draft.touch();
        },
      );
}

