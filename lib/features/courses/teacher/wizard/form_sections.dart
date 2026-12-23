// features/courses/teacher/wizard/form_sections.dart — the sections of the course form as widgets of their own (they
// were inline in course_form_screen.dart's build). Each reads the [CourseFormDraft] and the scoped
// [CourseFormProvider]; a callback hands back what only the screen can do (submit, remove the cover, open the editor).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart' show EduGeoLabels, EduSubject;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/edu_pickers.dart' show EduAreaPicker;
import 'package:flutter_education_app/features/courses/course_setup_views.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart' show RoadmapDraft, roadmapLevels, roadmapLevelLabel;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_tab.dart' show roadmapAllowedHere;
import 'package:flutter_education_app/features/courses/teacher/component/next_courses_field.dart';
import 'package:flutter_education_app/features/courses/teacher/component/recommended_courses_field.dart';
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/course_privacy_card.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/course_form_draft.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart' show wizardKindLabel;
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_kit.dart' show WzDashedBox, WzKindCard, WzStepper, WzTagPill, WzUnitField, wzSoft;
import 'package:flutter_education_app/features/quran/quran_api.dart' show quranOff;
import 'package:flutter_education_app/utils/widget/primary_menue.dart';
import 'package:flutter_education_app/utils/widget/text_field.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/features/courses/seats/seat_plan_section.dart';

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

/// The specialization. The course type ("live / recorded / both") is no longer asked (D-2470): it gated nothing, so a
/// new course is `both` and an edit keeps its stored value.
class CfTypeFields extends StatelessWidget {
  const CfTypeFields({super.key, required this.draft});

  final CourseFormDraft draft;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseFormProvider>();
    return MyPrimaryMenu(
      controller: draft.categoryCtrl,
      initValue: provider.selectedSpecialization,
      options: provider.specializations,
      haveLogo: false,
      onChange: (i) => provider.onChangeSpecialization(i, draft.categoryCtrl),
      label: 'choose_specialization'.tr,
    );
  }
}

/// Choice cards side by side, one under the other below [stackBelow] px.
Widget _choiceRow(List<Widget> cards, double stackBelow) => LayoutBuilder(builder: (context, box) {
      if (cards.length < 2 || box.maxWidth < MediaQuery.textScalerOf(context).scale(stackBelow)) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.sm), cards[i]],
        ]);
      }
      return IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: cards[i])],
        ]),
      );
    });

/// Two cards side by side from a control's width (360 px).
const double _twoAcross = AppWidth.control;

/// The first question of the wizard, "What will you teach?": a study subject or a course as two large cards, and a
/// Quran program only when the Quran hub opened the form (or the course is one). The program-kind lock is the
/// provider's ([CourseFormProvider.programKindLocked]): a course with students cannot change to or from Quran.
class CfKindFields extends StatelessWidget {
  const CfKindFields({super.key, required this.draft});

  final CourseFormDraft draft;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CourseFormProvider>();
    final v = p.programKind;
    final quranShown = v == 'quran' || (draft.quranOffered && !quranOff());
    bool closed(String k) => p.programKindLocked && (k == 'quran' || v == 'quran') && k != v;
    Widget card(String k, IconData icon, String sub) => WzKindCard(
          key: ValueKey('wizard.kind.$k'),
          icon: icon,
          title: wizardKindLabel(k),
          subtitle: sub.tr,
          selected: v == k,
          onTap: closed(k)
              ? null
              : () {
                  p.setProgramKind(k);
                  CfSubjectField.fill(draft, p);
                },
        );
    final cards = [
      card('subject', Icons.menu_book_rounded, 'r2_wz_kind_subject_sub'),
      card('course', Icons.workspace_premium_outlined, 'r2_wz_kind_course_sub'),
      if (quranShown) card('quran', Icons.auto_stories_rounded, 'th_wz_kind_quran_sub'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _choiceRow(cards, cards.length > 2 ? _Pair.from : _twoAcross),
      if (p.programKindLocked && quranShown) ...[
        const SizedBox(height: AppSpace.xs),
        Text('th_wz_kind_locked'.tr, style: AppType.meta(context)),
      ],
    ]);
  }
}

/// Under "a study subject": which one. Its name starts both titles, and the teacher may change them.
class CfSubjectField extends StatelessWidget {
  const CfSubjectField({super.key, required this.draft});

  final CourseFormDraft draft;

  /// The titles follow the chosen subject; with none (or a course) the name written for them is taken back.
  static void fill(CourseFormDraft draft, CourseFormProvider p) {
    final s = (p.eduCatalog?.subjects ?? const <EduSubject>[]).where((x) => x.id == p.subjectId).firstOrNull;
    draft.fillTitles(s?.nameAr ?? '', s?.nameEn ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CourseFormProvider>();
    final ar = AppConfig.lang == 'ar';
    final subjects = p.eduCatalog?.subjects ?? const [];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      CourseSubjectField(
        key: const ValueKey('wizard.subject'),
        subjects: subjects,
        subjectId: p.subjectId,
        none: ar ? 'اختر المادة' : 'Choose the subject',
        onSubject: (id) {
          p.setSubject(id);
          fill(draft, p);
        },
      ),
      const SizedBox(height: AppSpace.xs),
      Text(
          ar
              ? 'نكتب اسم المادة في العنوان بالعربي والإنجليزي، وتقدر تعدّله مثل ما تبي. إذا ما لقيت مادتك اكتب اسمها في العنوان.'
              : 'We write the subject\'s name in both titles, and you can change it as you like. If yours is not listed, write its name in the title.',
          style: AppType.meta(context)),
    ]);
  }
}

/// The second question, "How is it taught?": remote, in person or both, as the same cards in one row.
class CfDeliveryFields extends StatelessWidget {
  const CfDeliveryFields({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CourseFormProvider>();
    Widget card(String m, IconData icon) => WzKindCard(
          key: ValueKey('wizard.delivery.$m'),
          icon: icon,
          title: 'r2_wz_mode_$m'.tr,
          subtitle: 'r2_wz_mode_${m}_sub'.tr,
          selected: p.deliveryMode == m,
          onTap: () => p.setDeliveryMode(m),
        );
    return _choiceRow([
      card('online', Icons.videocam_outlined),
      card('in_person', Icons.groups_outlined),
      card('both', Icons.sync_alt_rounded),
    ], _Pair.from);
  }
}

/// The third question, only for an in-person course, "Where do you meet?": the students come to me (the centre),
/// I go to the student (home visits) or both; then the area, and the centre's private address for the centre / both.
/// Home visits hide while their kill switch (or seats by request) is off; a course already on one keeps its card.
class CfPlaceFields extends StatelessWidget {
  const CfPlaceFields({super.key, required this.draft, this.showSeats = true});

  final CourseFormDraft draft;

  /// The course's own seats question; a course sold by package leaves it to its packages.
  final bool showSeats;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CourseFormProvider>();
    final off = homeVisitsOff();
    Widget card(String k, IconData icon) => WzKindCard(
          key: ValueKey('wizard.place.$k'),
          icon: icon,
          title: 'r2_wz_place_$k'.tr,
          subtitle: 'r2_wz_place_${k}_sub'.tr,
          selected: p.inPersonPlace == k,
          onTap: () => p.setInPersonPlace(k),
        );
    // sold by package: no centre / home / both cards, each package picks its place (D-2480)
    final byPackage = p.soldByPackage;
    final cards = byPackage
        ? const <Widget>[]
        : [
            card('center', Icons.storefront_outlined),
            if (!off || p.inPersonPlace == 'home') card('home', Icons.directions_walk_rounded),
            if (!off || p.inPersonPlace == 'both') card('both', Icons.swap_horiz_rounded),
          ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (byPackage) ...[
        Text('ip_place_in_packages'.tr, key: const ValueKey('wizard.place.in_packages'), style: AppType.meta(context)),
        const SizedBox(height: AppSpace.lg),
      ],
      if (cards.length > 1) ...[
        _choiceRow(cards, _Pair.from),
        const SizedBox(height: AppSpace.lg),
      ],
      _Label(!byPackage && p.offersHome && !p.offersCenter ? 'r2_wz_area_home'.tr : 'r2_wz_area'.tr),
      EduAreaPicker(
        key: const ValueKey('wizard.place.area'),
        loadAreas: p.loadAreas,
        level1: p.area1,
        level2: p.area2,
        labels: p.eduCatalog?.geoLabels ?? const EduGeoLabels(),
        // the centre's private address; a home visit has none (the student gives theirs with the request)
        address: byPackage || p.offersCenter ? draft.address : null,
        required: true,
        split: true,
        onChanged: p.setArea,
      ),
      if (p.areaMissing && p.area1 == null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Text(courseAreaRequiredText(), style: AppType.meta(context).copyWith(color: context.colors.danger)),
        ),
      if (showSeats) ...[
        const SizedBox(height: AppSpace.lg),
        CfInPersonSeats(
          modes: [for (final m in p.offeredSeatModes) if (m != 'online') m],
          both: p.offersCenter && p.offersHome,
          capacityInPerson: p.capacityInPerson,
          capacityHome: p.capacityHome,
          missing: p.seatsMissing,
          onCapacity: p.setSeatCapacity,
        ),
      ],
    ]);
  }
}

/// The available seats of an in-person course («العدد المتاح», D-2470), under the place: one required number per
/// in-person place it offers (the centre, home visits), in every sub-mode and with the seat requests' kill switch on or
/// off. Plain values, no provider.
class CfInPersonSeats extends StatefulWidget {
  const CfInPersonSeats({
    super.key,
    required this.modes,
    required this.capacityInPerson,
    required this.capacityHome,
    required this.onCapacity,
    this.both = false,
    this.missing = false,
  });

  /// `in_person` (the centre) and / or `home`.
  final List<String> modes;
  final int? capacityInPerson, capacityHome;

  /// (mode, seats): null = the field was emptied.
  final void Function(String mode, int? seats) onCapacity;

  /// Both places are offered: each field names its place.
  final bool both;

  /// The save was refused for want of a number: an empty field says so.
  final bool missing;

  @override
  State<CfInPersonSeats> createState() => _CfInPersonSeatsState();
}

class _CfInPersonSeatsState extends State<CfInPersonSeats> {
  late final _ctrl = {
    'in_person': TextEditingController(text: _text(widget.capacityInPerson)),
    'home': TextEditingController(text: _text(widget.capacityHome)),
  };

  static String _text(int? n) => n == null ? '' : '$n';

  int? _value(String mode) => mode == 'home' ? widget.capacityHome : widget.capacityInPerson;

  @override
  void didUpdateWidget(CfInPersonSeats old) {
    super.didUpdateWidget(old);
    // the course's detail arrived after the first build (an edit): show its numbers
    for (final m in _ctrl.keys) {
      final c = _ctrl[m]!;
      if (int.tryParse(c.text.trim()) != _value(m)) c.text = _text(_value(m));
    }
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _label(String mode) => !widget.both
      ? 'ip_seats_avail'.tr
      : mode == 'home'
          ? 'ip_seats_avail_home'.tr
          : 'ip_seats_avail_center'.tr;

  Widget _field(BuildContext context, String mode) {
    final missing = widget.missing && _value(mode) == null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _Label(_label(mode)),
      AppNumberField.plain(
        key: ValueKey('wizard.place.seats.$mode'),
        controller: _ctrl[mode],
        label: _label(mode),
        min: 1,
        max: 100000,
        required: true,
        unit: 'seat_unit'.tr,
        onChanged: (v) => widget.onCapacity(mode, v == null || v < 1 ? null : v.toInt()),
      ),
      if (missing)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Text(seatInPersonRequiredText(), style: AppType.meta(context).copyWith(color: context.colors.danger)),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.modes.isEmpty) return const SizedBox.shrink();
    return Column(key: const ValueKey('wizard.place.seats'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      LayoutBuilder(builder: (context, box) {
        final fields = [for (final m in widget.modes) _field(context, m)];
        if (fields.length < 2 || box.maxWidth < MediaQuery.textScalerOf(context).scale(_twoAcross * 2)) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < fields.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.md), fields[i]],
          ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < fields.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.md), Expanded(child: fields[i])],
        ]);
      }),
      const SizedBox(height: AppSpace.xs),
      Text('ip_seats_avail_sub'.tr, style: AppType.meta(context)),
    ]);
  }
}

/// Who it's for and where (D-1314): the program type, stages and grades, subject, delivery mode, area and address.
class CfAudienceFields extends StatelessWidget {
  const CfAudienceFields({super.key, required this.draft, this.part = CourseSetupPart.all, this.showKind = true});

  final CourseFormDraft draft;

  /// Draw the program type above the targets (the wizard asks it on its first step instead, [CfKindFields]).
  final bool showKind;

  /// The half drawn: the wizard shows "Who is it for?" and "Where do you teach?" as two sections.
  final CourseSetupPart part;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseFormProvider>();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // the program type (home v2): a study subject or a learning course; the Quran program only while its tab is on
      if (showKind && part != CourseSetupPart.where && !provider.setupLoadFailed) ...[
        CourseProgramKindField(
          value: provider.programKind,
          locked: provider.programKindLocked,
          quran: !quranOff(),
          onChanged: provider.setProgramKind,
        ),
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
          subjectTargetMissing: provider.subjectTargetMissing,
          part: part,
          showSubject: showKind,
        ),
    ]);
  }
}

/// Seats by request (server 0227, track F) on the price step: the switch, one card per offered mode ("No limit | A set
/// number", a stepper) and how a request is accepted. Hidden with the kill switch `courses.seat_requests`.
class CfSeatFields extends StatelessWidget {
  const CfSeatFields({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CourseFormProvider>();
    return CourseSeatPlanSection(
      deliveryMode: p.deliveryMode,
      inPersonPlace: p.inPersonPlace,
      byRequest: p.joinByRequest,
      onByRequest: p.setJoinByRequest,
      capacityOnline: p.capacityOnline,
      capacityInPerson: p.capacityInPerson,
      capacityHome: p.capacityHome,
      onCapacity: p.setSeatCapacity,
      inPersonMissing: p.seatsMissing,
      limited: p.seatLimited,
      onLimited: p.setSeatLimited,
      autoAccept: p.seatAutoAccept,
      onAutoAccept: p.setSeatAutoAccept,
      inPersonElsewhere: true,
    );
  }
}

/// Expected hours. [compact]: the stepper alone (the wizard row draws the question beside it).
class CfHoursField extends StatelessWidget {
  const CfHoursField({super.key, required this.draft, this.compact = false});

  final CourseFormDraft draft;
  final bool compact;

  @override
  Widget build(BuildContext context) => compact
      ? WzStepper(controller: draft.hours, label: 'expected_hours_label'.tr, decimals: 1)
      : AppNumberField(controller: draft.hours, label: 'expected_hours_label'.tr, min: 0, decimals: 1);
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

/// Tea1Wizard "Level and keywords": the level as a segmented pill (no level · beginner · intermediate · advanced),
/// the topic words as pills with a dashed "+ Add a word", and the line on why they matter. Personal courses only
/// (D-120): [show] is false for an organization course.
class CfLevelTagsFields extends StatefulWidget {
  const CfLevelTagsFields({super.key});

  static bool show(BuildContext context, CourseFormDraft draft) => roadmapAllowedHere(context) && draft.course?.org == null;

  @override
  State<CfLevelTagsFields> createState() => _CfLevelTagsFieldsState();
}

class _CfLevelTagsFieldsState extends State<CfLevelTagsFields> {
  final _ctrl = TextEditingController();
  bool _adding = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add(CourseFormProvider p) {
    if (p.addTag(_ctrl.text)) {
      _ctrl.clear();
      setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CourseFormProvider>();
    const levels = <String?>[null, ...roadmapLevels];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppWidth.control * 1.2),
          child: AppTabs(
            key: const ValueKey('wizard.level'),
            expand: true,
            items: [for (final l in levels) AppTabItem(roadmapLevelLabel(l))],
            index: levels.indexOf(p.level).clamp(0, levels.length - 1),
            onChanged: (i) => p.setLevel(levels[i]),
          ),
        ),
      ),
      const SizedBox(height: AppSpace.md),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (final tag in p.tags) WzTagPill(text: tag, onRemove: () => p.removeTag(tag)),
        if (p.tags.length < RoadmapDraft.maxTags && !_adding)
          WzDashedBox(
            radius: AppRadius.pill,
            child: AppButton.ghost(
              key: const ValueKey('wizard.tag.add'),
              label: 't1_wz_add_word'.tr,
              icon: Icons.add_rounded,
              size: AppButtonSize.sm,
              onPressed: () => setState(() => _adding = true),
            ),
          ),
      ]),
      if (_adding) ...[
        const SizedBox(height: AppSpace.sm),
        Row(children: [
          Expanded(
            child: AppField(
              key: const ValueKey('wizard.tag.field'),
              controller: _ctrl,
              label: 't1_wz_add_word'.tr,
              hint: _t('مثال: تفاضل', 'e.g. Calculus'),
              maxLength: RoadmapDraft.tagLength,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _add(p),
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          AppButton.secondary(label: 'add'.tr, size: AppButtonSize.sm, onPressed: () => _add(p)),
        ]),
      ],
      const SizedBox(height: AppSpace.sm),
      Text('t1_wz_words_hint'.tr, style: AppType.meta(context)),
    ]);
  }
}

/// Tea1Wizard "Path": next courses (or a note with "Edit path" when the Path tab owns them, D-120) and the
/// recommended courses.
class CfPathFields extends StatelessWidget {
  const CfPathFields({super.key, required this.onOpenPath});

  final VoidCallback onOpenPath;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseFormProvider>();
    final set = AppAreaScope.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (provider.nextCoursesInPath)
        // ONE place to edit the path: the course's Path tab (D-120)
        Container(
          key: const ValueKey('wizard.path.note'),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          decoration: BoxDecoration(color: wzSoft(context), borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.md,
            runSpacing: AppSpace.sm,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                ExcludeSemantics(child: Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: set.ink)),
                const SizedBox(width: AppSpace.xs),
                Flexible(child: Text('t1_wz_path_note'.tr, style: AppType.label(context).copyWith(fontWeight: FontWeight.w500))),
              ]),
              AppButton.secondary(
                key: const ValueKey('wizard.path.edit'),
                label: 't1_wz_path_edit'.tr,
                size: AppButtonSize.sm,
                onPressed: onOpenPath,
              ),
            ],
          ),
        )
      else ...[
        Text('next_course_label'.tr, style: AppType.label(context)),
        const SizedBox(height: AppSpace.xxs),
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

