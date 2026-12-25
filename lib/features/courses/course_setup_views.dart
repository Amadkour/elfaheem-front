// lib/features/courses/course_setup_views.dart — the course setup, drawn from plain values (D-1314):
//   CourseSetupSection   the teacher's form block: targets (removable chips), subject, delivery mode, area + address
//   CourseSetupLoadError the form block's place when the course's detail failed to load (an error line + Retry)
//   CourseWhoWhereBlock  the course page's compact "Who it's for / Where" block (target chips, delivery badge, areas)
// Neither reads a provider or makes a request: the caller loads the catalog and hands over the values.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/edu_pickers.dart';
import 'package:flutter_education_app/features/courses/course_setup.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space_parts.dart' show CourseInfoSection;

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// The delivery mode's name.
String courseDeliveryLabel(String mode) => switch (mode) {
      'in_person' => _t('حضوري', 'In person'),
      'both' => _t('عن بعد وحضوري', 'Online and in person'),
      _ => _t('عن بعد', 'Online'),
    };

/// The delivery mode's one line under its name (the form's radio cards).
String courseDeliverySub(String mode) => switch (mode) {
      'in_person' => _t('في مكان محدد', 'At a set place'),
      'both' => _t('عن بعد وحضوري', 'Online and in person'),
      _ => _t('من المنصة', 'On the platform'),
    };

/// Which half of [CourseSetupSection] to draw: who it is for (stages, subject) or where (delivery, area, address).
enum CourseSetupPart { all, who, where }

IconData _deliveryIcon(String mode) => switch (mode) {
      'in_person' => Icons.place_outlined,
      'both' => Icons.swap_horiz_rounded,
      _ => Icons.videocam_outlined,
    };

/// The bilingual text of the server's 422 `course_area_required`.
String courseAreaRequiredText() => _t('اختر المحافظة أو المنطقة للدورة الحضورية', 'Pick the area for an in-person course');

/// The bilingual text of the server's 422 `subject_target_required`: a study subject serves at least one stage
/// (a whole stage or one of its grades).
String courseSubjectTargetRequiredText() =>
    _t('اختر المرحلة أو الصف الذي تخدمه المادة الدراسية', 'Pick the stage or grade this study subject serves');

/// A 48 px pill that is selected or not.
class _Pick extends StatelessWidget {
  const _Pick({required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: ExcludeSemantics(
        // the pill is 38 high inside a full touch target
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                decoration: BoxDecoration(
                  color: selected ? set.a : c.cardBg,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: selected ? set.a : c.kit.line, width: AppBorder.strong),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[
                    Icon(icon, size: AppIconSize.sm, color: selected ? c.onHero : c.textMedium),
                    const SizedBox(width: AppSpace.xs),
                  ],
                  Flexible(
                    child: Text(label,
                        style: AppType.label(context).copyWith(color: selected ? c.onHero : c.textDark, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A chosen target with its remove button.
class _TargetChip extends StatelessWidget {
  const _TargetChip({required this.label, required this.onRemove});
  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '${_t('إزالة', 'Remove')} $label',
      child: ExcludeSemantics(
        child: Material(
          color: c.primaryTint,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.chipAll, side: BorderSide(color: c.primary, width: AppBorder.hairline)),
          child: InkWell(
            borderRadius: AppRadius.chipAll,
            onTap: onRemove,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.sm),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: Text(label, style: AppType.row(context).copyWith(color: c.primary, fontWeight: FontWeight.w700))),
                  const SizedBox(width: AppSpace.xs),
                  Icon(Icons.close_rounded, size: AppIconSize.sm, color: c.primary),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The form block. [targets] are the chosen audiences; [onToggleTarget] adds one that is missing and removes one that
/// is there (a whole stage is `gradeId: null`). The area tile shows only for in-person and both.
class CourseSetupSection extends StatefulWidget {
  const CourseSetupSection({
    super.key,
    required this.stages,
    required this.subjects,
    required this.targets,
    required this.onToggleTarget,
    required this.subjectId,
    required this.onSubject,
    required this.deliveryMode,
    required this.onDeliveryMode,
    required this.loadAreas,
    required this.onArea,
    required this.address,
    this.area1,
    this.area2,
    this.labels = const EduGeoLabels(),
    this.areaMissing = false,
    this.subjectTargetMissing = false,
    this.part = CourseSetupPart.all,
    this.showSubject = true,
  });

  /// Draw the subject under the stages; the wizard asks it first, beside the type ([CourseSubjectField]).
  final bool showSubject;

  /// The half drawn (the wizard puts the two halves in two sections).
  final CourseSetupPart part;

  final List<EduStage> stages;
  final List<EduSubject> subjects;
  final List<CourseTarget> targets;
  final void Function(CourseTarget target) onToggleTarget;
  final int? subjectId;
  final ValueChanged<int?> onSubject;
  final String deliveryMode;
  final ValueChanged<String> onDeliveryMode;
  final EduAreaLoader loadAreas;
  final void Function(EduArea level1, EduArea? level2) onArea;
  final EduArea? area1, area2;
  final EduGeoLabels labels;
  final TextEditingController address;

  /// The save was refused for want of an area: the tile says so.
  final bool areaMissing;

  /// A study subject was saved with no grade: the stages say so (shown only while no grade is chosen).
  final bool subjectTargetMissing;

  @override
  State<CourseSetupSection> createState() => _CourseSetupSectionState();
}

class _CourseSetupSectionState extends State<CourseSetupSection> {
  CourseTarget _target(EduStage s, EduGrade? g) => CourseTarget(
        stageId: s.id,
        gradeId: g?.id,
        stageAr: s.nameAr,
        stageEn: s.nameEn,
        gradeAr: g?.nameAr ?? '',
        gradeEn: g?.nameEn ?? '',
      );

  /// One stage as a card (Tea1Wizard audience): its name and "Whole stage" on one line, its grades under them; the
  /// card is on the area tint while anything of it is chosen.
  Widget _stageCard(BuildContext context, EduStage s) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final whole = widget.targets.contains(_target(s, null));
    final any = widget.targets.any((t) => t.stageId == s.id);
    return AnimatedContainer(
      key: ValueKey('course_setup.stage.${s.id}'),
      duration: AppMotion.of(context).fast,
      padding: AppSpace.card,
      decoration: BoxDecoration(
        color: any ? Color.lerp(c.cardBg, set.tint, .5) : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: any ? set.a.withValues(alpha: .35) : c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xs,
          children: [
            Text(s.name, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
            _Pick(
              label: _t('المرحلة كاملة', 'Whole stage'),
              icon: Icons.check_rounded,
              selected: whole,
              onTap: () => widget.onToggleTarget(_target(s, null)),
            ),
          ],
        ),
        if (s.hasGrades) ...[
          Wrap(spacing: AppSpace.xs, children: [
            for (final g in s.grades)
              _Pick(
                label: g.name,
                selected: widget.targets.contains(_target(s, g)),
                onTap: () => widget.onToggleTarget(_target(s, g)),
              ),
          ]),
        ],
      ]),
    );
  }

  List<Widget> _who(BuildContext context) => [
        if (widget.stages.isEmpty)
          Text(_t('المراحل الدراسية غير متاحة الآن', 'Study levels are not available right now'), style: AppType.meta(context))
        else
          for (var i = 0; i < widget.stages.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.sm),
            _stageCard(context, widget.stages[i]),
          ],
        // a chosen target the catalog no longer lists stays visible, so it can be removed
        if (widget.targets.any((t) => !widget.stages.any((s) => s.id == t.stageId))) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final t in widget.targets.where((t) => !widget.stages.any((s) => s.id == t.stageId)))
              _TargetChip(label: t.label, onRemove: () => widget.onToggleTarget(t)),
          ]),
        ],
        if (widget.subjectTargetMissing && !widget.targets.any((t) => t.stageId > 0))
          Padding(
            key: const ValueKey('course_setup.subject_target_missing'),
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Semantics(
              liveRegion: true,
              child: Text(courseSubjectTargetRequiredText(), style: AppType.meta(context).copyWith(color: context.colors.danger)),
            ),
          ),
        if (widget.showSubject) ...[
          const SizedBox(height: AppSpace.lg),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: Text.rich(
              TextSpan(text: _t('المادة', 'Subject'), children: [TextSpan(text: '  ${_t('اختياري', 'optional')}', style: AppType.meta(context))]),
              style: AppType.label(context).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          CourseSubjectField(subjects: widget.subjects, subjectId: widget.subjectId, onSubject: widget.onSubject),
        ],
      ];

  List<Widget> _where(BuildContext context) {
    final inPerson = widget.deliveryMode != 'online';
    Widget option(String m) => _Mode(
          key: ValueKey('course_setup.mode.$m'),
          title: courseDeliveryLabel(m),
          subtitle: courseDeliverySub(m),
          selected: widget.deliveryMode == m,
          onTap: () => widget.onDeliveryMode(m),
        );
    const modes = ['online', 'in_person', 'both'];
    return [
      LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < _Mode.across) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < modes.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.sm), option(modes[i])],
          ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < modes.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: option(modes[i]))],
        ]);
      }),
      if (inPerson) ...[
        const SizedBox(height: AppSpace.lg),
        EduAreaPicker(
          loadAreas: widget.loadAreas,
          level1: widget.area1,
          level2: widget.area2,
          labels: widget.labels,
          address: widget.address,
          required: true,
          split: true,
          onChanged: widget.onArea,
        ),
        if (widget.areaMissing && widget.area1 == null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text(courseAreaRequiredText(), style: AppType.meta(context).copyWith(color: context.colors.danger)),
          ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final part = widget.part;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (part != CourseSetupPart.where) ..._who(context),
        if (part == CourseSetupPart.all) const SizedBox(height: AppSpace.lg),
        if (part != CourseSetupPart.who) ..._where(context),
      ],
    );
  }
}

/// The study subject of a course, from the catalogue.
class CourseSubjectField extends StatelessWidget {
  const CourseSubjectField({super.key, required this.subjects, required this.subjectId, required this.onSubject, this.none});

  final List<EduSubject> subjects;
  final int? subjectId;
  final ValueChanged<int?> onSubject;

  /// The words of the empty choice ("No subject").
  final String? none;

  @override
  Widget build(BuildContext context) => subjects.isEmpty
      ? Text(_t('المواد مو متاحة الحين', 'Subjects are not available right now'), style: AppType.meta(context))
      : AppDropdown<int?>(
          value: subjects.any((s) => s.id == subjectId) ? subjectId : null,
          items: [
            DropdownMenuItem<int?>(value: null, child: Text(none ?? _t('بدون مادة', 'No subject'))),
            for (final s in subjects) DropdownMenuItem<int?>(value: s.id, child: Text(s.name)),
          ],
          onChanged: onSubject,
        );
}

/// A delivery mode as a radio card: the radio at the start, the name and one line; the chosen one on the area tint.
class _Mode extends StatelessWidget {
  const _Mode({super.key, required this.title, required this.subtitle, required this.selected, required this.onTap});

  final String title, subtitle;
  final bool selected;
  final VoidCallback? onTap;

  /// The narrowest box that takes the three modes across.
  static const double across = 560;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? Color.lerp(c.cardBg, set.tint, .5) : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? set.a : c.kit.line, width: AppBorder.strong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: AppSpace.card,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                  size: AppIconSize.lg, color: selected ? set.a : c.kit.line),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(subtitle, style: AppType.meta(context)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The program type (D-1343, home v2): a study subject (it serves a stage and grade, which the targets below then
/// require), a learning course, or (while the Quran tab is on, [quran]) a Quran program. [locked] = the course has
/// students: the server refuses a change to or from a Quran program then (409 `program_kind_locked`), so the Quran
/// choice is closed and a Quran program keeps its type; course <-> subject stays free.
class CourseProgramKindField extends StatelessWidget {
  const CourseProgramKindField({super.key, required this.value, required this.onChanged, this.locked = false, this.quran = true});

  /// course | subject | quran.
  final String value;
  final ValueChanged<String> onChanged;
  final bool locked;

  /// The Quran tab is on: the Quran program is offered (a Quran program being edited always shows its own choice).
  final bool quran;

  @override
  Widget build(BuildContext context) {
    final v = courseProgramKind(value);
    final quranShown = quran || v == 'quran';
    bool closed(String k) => locked && (k == 'quran' || v == 'quran') && k != v;
    Widget option(String k, String title, String sub) => _Mode(
          key: ValueKey('course_setup.kind.$k'),
          title: title,
          subtitle: sub,
          selected: v == k,
          onTap: closed(k) ? null : () => onChanged(k),
        );
    final options = [
      option('subject', _t('مادة دراسية', 'Study subject'),
          _t('تخدم مرحلة وصفًّا دراسيًّا، وتظهر للطلاب في «المواد الدراسية»', 'Serves a stage and grade; students find it under "Study subjects"')),
      option('course', _t('دورة تعليمية', 'Learning course'),
          _t('مهارة أو موضوع لأي متعلّم، وتظهر في «الدورات»', 'A skill or topic for any learner; listed under "Courses"')),
      if (quranShown)
        option('quran', _t('برنامج تحفيظ قرآن', 'Quran program'),
            _t('يظهر في قائمة معلمي القرآن، وتنطبق عليه قواعد الحجز', 'Listed under the Quran teachers, with its booking rules')),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Text(_t('ماذا تضيف؟', 'What are you adding?'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
        ),
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < _Mode.across) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < options.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.sm), options[i]],
            ]);
          }
          return IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < options.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: options[i])],
            ]),
          );
        }),
        if (locked) ...[
          const SizedBox(height: AppSpace.xs),
          Text(
            _t('للدورة طلاب مسجّلون: لا يمكن التحويل من برنامج القرآن أو إليه', 'The course has students: it cannot change to or from a Quran program'),
            style: AppType.meta(context),
          ),
        ],
      ],
    );
  }
}

/// Shown instead of [CourseSetupSection] when the edit form could not load the course's detail: editing the section
/// then would send nothing, so the teacher retries first (D-1315).
class CourseSetupLoadError extends StatelessWidget {
  const CourseSetupLoadError({super.key, required this.onRetry, this.busy = false});
  final VoidCallback onRetry;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      liveRegion: true,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpace.sm,
        runSpacing: AppSpace.xs,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.error_outline_rounded, size: AppIconSize.sm, color: c.danger),
            const SizedBox(width: AppSpace.xs),
            Flexible(
              child: Text(_t('تعذّر تحميل «لمن هذا الدورة وأين».', 'Could not load "Who it\'s for / Where".'),
                  style: AppType.meta(context).copyWith(color: c.danger)),
            ),
          ]),
          AppButton.secondary(label: _t('إعادة المحاولة', 'Retry'), icon: Icons.refresh_rounded, onPressed: busy ? null : onRetry),
        ],
      ),
    );
  }
}

/// The course page block. Draws nothing for a course with nothing to say (an older server, an online course with no
/// targets), so the page never shows an empty card.
class CourseWhoWhereBlock extends StatelessWidget {
  const CourseWhoWhereBlock({super.key, required this.setup});
  final CourseSetup setup;

  @override
  Widget build(BuildContext context) {
    if (setup.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final area = setup.area;
    final where = area == null ? null : [area.name, if (area.parent != null) area.parent!.name].join(_t('، ', ', '));
    return CourseInfoSection(
      title: _t("لمن هذا الدورة وأين", "Who it's for / Where"),
      icon: Icons.groups_2_outlined,
      children: [
        if (setup.targets.isNotEmpty)
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final t in setup.targets) AppStatusBadge(label: t.label, tone: AppTone.brand),
          ]),
        if (setup.subject != null) ...[
          const SizedBox(height: AppSpace.sm),
          Row(children: [
            Icon(Icons.menu_book_outlined, size: AppIconSize.sm, color: c.textLight),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(setup.subject!.name, style: AppType.row(context))),
          ]),
        ],
        const SizedBox(height: AppSpace.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppStatusBadge(label: [courseDeliveryLabel(setup.deliveryMode), ...setup.placeBits].join(' · '), icon: _deliveryIcon(setup.deliveryMode)),
        ),
        if (setup.inPerson && where != null) ...[
          const SizedBox(height: AppSpace.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.place_outlined, size: AppIconSize.sm, color: c.textLight),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(where, style: AppType.row(context))),
          ]),
        ],
        if (setup.inPerson && setup.address != null) ...[
          const SizedBox(height: AppSpace.xs),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.signpost_outlined, size: AppIconSize.sm, color: c.textLight),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(setup.address!, style: AppType.meta(context))),
          ]),
        ],
      ],
    );
  }
}
