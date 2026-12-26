// features/courses/teacher/wizard/step_panels.dart — the body of each of the four wizard steps (D-2311): the cards that
// ride up over the hero. Every field, kill switch and provider call of the old long form is here, grouped by step; the
// review folds privacy and path, the weekly times and the extras into "More options". The shell
// (course_form_screen.dart) owns the actions that need the screen (cover removal, saving, the Path editor).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart' show StuHome;
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceDayName, recurrenceWeekOrder;
import 'package:flutter_education_app/features/courses/course_setup_views.dart' show CourseSetupPart;
import 'package:flutter_education_app/features/courses/teacher/component/add_item_dialog.dart';
import 'package:flutter_education_app/features/courses/teacher/component/course_progress_status_card.dart';
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/course_reel_field.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/course_form_draft.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/form_parts.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/form_sections.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/package_flow.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/place_prices.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show kSeatRequestsFeature;
import 'package:flutter_education_app/features/courses/teacher/wizard/weekly_slot_sheet.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_frame.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_kit.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX, CourseStatus;
import 'package:flutter_education_app/features/home/teacher/schedules/schedules_provider.dart' show kDayOrder;
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart' show TeaTag;
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';

/// What the steps ask the screen to do.
class WizardActions {
  const WizardActions({
    required this.removeCover,
    required this.openPath,
    required this.goTo,
    required this.toggleStatus,
    required this.changeProgress,
    required this.addSlot,
    required this.editSlot,
    required this.deleteSlot,
    required this.changeCover,
    required this.confirmRemoveCover,
  });

  final Future<void> Function() removeCover;
  final VoidCallback openPath;
  final ValueChanged<CourseWizardStep> goTo;
  final VoidCallback toggleStatus;
  final ValueChanged<CourseStatus> changeProgress;
  final VoidCallback addSlot;
  final ValueChanged<int> editSlot;
  final ValueChanged<int> deleteSlot;

  /// Pick, crop and set a new cover.
  final VoidCallback changeCover;

  /// Ask, then remove the cover ([removeCover]).
  final VoidCallback confirmRemoveCover;
}

/// The weekly slots in the order the form keeps them: the saved ones, then the new ones.
List<WeeklySlotValue> wizardSlots(CourseFormProvider p) => [
      for (final s in p.form.schedules) (day: s.day, start: s.startTime, end: s.endTime),
      for (final s in p.pendingSchedules) (day: s.day, start: s.startTime, end: s.endTime),
    ];

/// The cards of [step].
class WizardStepBody extends StatelessWidget {
  const WizardStepBody({super.key, required this.step, required this.draft, required this.actions, this.flow});

  final CourseWizardStep step;
  final CourseFormDraft draft;
  final WizardActions actions;

  /// The courses -> packages flow (null = the wizard as it was, pricing included).
  final PackagesFlow? flow;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CourseFormProvider>();
    final cards = flow != null
        ? switch (step) {
            // what -> for whom -> its name: the stage and grade sit right under the subject they belong to, before the
            // title, the cover and the specialization
            CourseWizardStep.basics => () {
                final what = _basics(context);
                final at = what.indexWhere((w) => w.key == _basicsKey);
                return [...what.take(at < 0 ? what.length : at), ..._audience(context), ...what.skip(at < 0 ? what.length : at)];
              }(),
            CourseWizardStep.audience => _how(context, p),
            CourseWizardStep.pricing => [_card(WzHead(icon: Icons.inventory_2_outlined, title: step.label), [WzPackageStep(flow: flow!)])],
            CourseWizardStep.review => _reviewPackages(context, p),
          }
        : switch (step) {
            CourseWizardStep.basics => _basics(context),
            CourseWizardStep.audience => _audience(context),
            CourseWizardStep.pricing => _pricing(context, p),
            CourseWizardStep.review => _review(context, p),
          };
    // Tea1Wizard: ONE card per step, its sections apart on a dashed rule (a section whose kill switch is off is
    // left out with its rule)
    return AppCard(key: ValueKey('wizard.card.${step.name}'), child: _sections(cards));
  }

  /// [cards] one under the other on a dashed rule, leaving out a section whose kill switch is off.
  static Widget _sections(List<Widget> cards) {
    final shown = cards.where((w) => !_hidden(w)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < shown.length; i++) ...[if (i > 0) const WzDashedRule(), shown[i]],
    ]);
  }

  /// A section behind a kill switch that is off (any of its nested ParentComponents).
  static bool _hidden(Widget w) {
    if (w is! ParentComponent) return false;
    final id = w.featureKey;
    if (id != null && AppConfig.disableList.contains(id)) return true;
    return _hidden(w.child);
  }

  Widget _card(Widget head, List<Widget> body) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        head,
        const SizedBox(height: AppSpace.md),
        ...body,
      ]);

  // ── 1 · type and basics ────────────────────────────────────────────────────

  /// The title and description section (the packages flow puts the audience before it).
  static const _basicsKey = ValueKey('wizard.section.basics');

  List<Widget> _basics(BuildContext context) => [
        if (!context.read<CourseFormProvider>().setupLoadFailed) ...[
          ParentComponent(
            featureKey: 'course_form.audience',
            child: _card(WzHead(icon: Icons.category_outlined, title: 'r2_wz_kind_q'.tr), [CfKindFields(draft: draft)]),
          ),
          if (context.read<CourseFormProvider>().programKind == 'subject')
            ParentComponent(
              featureKey: 'course_form.audience',
              child: _card(WzHead(icon: Icons.menu_book_outlined, title: AppConfig.lang == 'ar' ? 'وش المادة؟' : 'Which subject?'), [CfSubjectField(draft: draft)]),
            ),
          if (flow == null) ...[
            ParentComponent(
              featureKey: 'course_form.audience',
              child: _card(WzHead(icon: Icons.co_present_outlined, title: 'r2_wz_mode_q'.tr), [const CfDeliveryFields()]),
            ),
            // in person: only the available seats; the course never asks where it meets (each package does)
            if (context.read<CourseFormProvider>().inPerson)
              ParentComponent(
                featureKey: 'course_form.audience',
                child: _card(WzHead(icon: Icons.event_seat_outlined, title: 'r2_wz_seats'.tr), [CfPlaceFields(draft: draft)]),
              ),
          ],
        ],
        ParentComponent(
          key: _basicsKey,
          featureKey: 'course_form.basic_info',
          child: _card(WzHead(icon: Icons.notes_rounded, title: 't1_wz_basics'.tr), [CfBasicsFields(draft: draft)]),
        ),
        ParentComponent(
          featureKey: 'course_form.basic_info',
          child: _card(WzHead(icon: Icons.image_outlined, title: 't1_wz_cover'.tr), [
            WzCoverField(
              subjectKey: wizardSubjectKey(draft, context.read<CourseFormProvider>()),
              title: wizardTitle(draft),
              bytes: draft.logoBytes,
              url: draft.coverUrl,
              onChange: actions.changeCover,
              onRemove: draft.logoBytes != null || (draft.coverUrl ?? '').isNotEmpty ? actions.confirmRemoveCover : null,
            ),
            const SizedBox(height: AppSpace.sm),
            Text('t1_wz_cover_hint'.tr, style: AppType.meta(context)),
          ]),
        ),
        // no "live / recorded / both" question any more (D-2470): it gated nothing, the teacher goes live and records
        // freely; the card keeps the specialization. A study subject has none: the admin's subject carries it
        if (context.read<CourseFormProvider>().programKind != 'subject')
        ParentComponent(
          featureKey: 'course_form.basic_info',
          child: _card(WzHead(icon: Icons.local_offer_outlined, title: 'Specialization'.tr), [CfTypeFields(draft: draft)]),
        ),
      ];

  // ── packages flow · "how do I teach" ───────────────────────────────────────

  List<Widget> _how(BuildContext context, CourseFormProvider p) => [
        ParentComponent(
          featureKey: 'course_form.audience',
          child: _card(WzHead(icon: Icons.co_present_outlined, title: 'r2_wz_mode_q'.tr), [const CfDeliveryFields()]),
        ),
        if (p.deliveryMode != 'in_person')
          ParentComponent(
            featureKey: 'course_form.audience',
            child: _card(WzHead(icon: Icons.ondemand_video_outlined, title: AppConfig.lang == 'ar' ? 'كيف يتعلم الطالب عن بُعد؟' : 'How do students learn remotely?'), [const CfTeachingTypeFields()]),
          ),
        // no place question: each package says where (at the centre or by agreement with the student)
      ];

  // ── 3 · price, plans and the home card ─────────────────────────────────────

  Widget _plan(BuildContext context, CourseFormProvider p, int index, String title, String labelKey, TextEditingController ctrl, int months) {
    final sym = p.selectedCurrency.symbol;
    final per = wizardPerMonth(ctrl.text, months);
    final hint = months == 1
        ? 't1_wz_monthly_note'.tr
        : per.isEmpty
            ? ''
            : '${'t1_wz_means'.tr} $per $sym ${'t1_wz_per_month'.tr}${months == 6 ? ' ${'t1_wz_approx'.tr}' : ''}';
    return WzPlan(
      key: ValueKey('wizard.plan.$index'),
      title: title,
      tag: index == 0 ? 't1_wz_main'.tr : 't1_wz_optional'.tr,
      main: index == 0,
      field: WzUnitField(controller: ctrl, label: labelKey.tr, unit: sym, decimals: true, big: true),
      hint: hint,
      isDefault: p.defaultPlanIndex == index,
      onDefault: () => p.onChangeDefaultPlan(index),
    );
  }

  List<Widget> _pricing(BuildContext context, CourseFormProvider p) {
    final plans = [
      _plan(context, p, 0, 't1_wz_plan_year'.tr, 'price_yearly_label', draft.price, 12),
      _plan(context, p, 1, 't1_wz_plan_six'.tr, 'price_six_months_label', draft.priceSixMonths, 6),
      _plan(context, p, 2, 't1_wz_plan_month'.tr, 'price_monthly_label', draft.priceMonthly, 1),
    ];
    final hasDiscount = draft.discountPercent.text.trim().isNotEmpty || draft.discountDays.text.trim().isNotEmpty;
    return [
      ParentComponent(
        featureKey: 'course_form.basic_info',
        child: _card(
          WzHead(
            icon: Icons.account_balance_wallet_outlined,
            title: 't1_wz_plans'.tr,
            trailing: ParentComponent(featureKey: 'course_form.currency', child: WzCurrencyMenu(selected: p.selectedCurrency, onChanged: p.onChangeCurrency)),
          ),
          [
            // Yearly = the existing price field; the other two plans are optional (empty = not offered).
            WzThree(children: plans),
            const SizedBox(height: AppSpace.md),
            WzNote(text: 't1_wz_plans_note'.tr),
          ],
        ),
      ),
      if (p.priceRowPlaces.isNotEmpty)
        ParentComponent(
          featureKey: 'course_form.basic_info',
          child: _card(WzHead(icon: Icons.storefront_outlined, title: 'r2_wz_place_prices'.tr), [CfPlacePrices(draft: draft)]),
        ),
      if (!p.setupLoadFailed)
        ParentComponent(
          featureKey: kSeatRequestsFeature,
          child: _card(WzHead(icon: Icons.event_seat_outlined, title: 'r2_wz_seats'.tr), [const CfSeatFields()]),
        ),
      ParentComponent(
        featureKey: 'course_form.advanced',
        child: _card(
          WzHead(
            icon: Icons.percent_rounded,
            title: 't1_wz_discount'.tr,
            note: 't1_wz_optional_word'.tr,
            trailing: hasDiscount
                ? InkWell(
                    key: const ValueKey('wizard.discount.remove'),
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                    onTap: () {
                      draft.discountPercent.clear();
                      draft.discountDays.clear();
                      draft.removeDiscount = true;
                      draft.touch();
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: AppTouch.min),
                      child: Center(
                        widthFactor: 1,
                        child: Text('remove_discount_btn'.tr,
                            style: AppType.label(context).copyWith(color: context.colors.kit.error.ink, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  )
                : null,
          ),
          [CfDiscountFields(draft: draft)],
        ),
      ),
      ParentComponent(
        featureKey: 'course_form.basic_info',
        child: _card(WzHead(icon: Icons.visibility_outlined, title: 't1_wz_price_seen'.tr), [WzPriceSeen(draft: draft)]),
      ),
      // the price on the student home's card (decision 11: on for a new course); the course's page always shows it
      ParentComponent(
        featureKey: 'course.price_on_home',
        child: _card(WzHead(icon: Icons.home_outlined, title: 'th_wz_home_title'.tr), [WzHomePrice(draft: draft)]),
      ),
    ];
  }

  // ── 2 · audience and place ─────────────────────────────────────────────────

  List<Widget> _audience(BuildContext context) => [
        ParentComponent(
          featureKey: 'course_form.audience',
          child: _card(WzHead(icon: Icons.school_outlined, title: 't1_wz_audience_q'.tr),
              [CfAudienceFields(draft: draft, part: CourseSetupPart.who, showKind: false)]),
        ),
      ];

  // ── more options · privacy and path ────────────────────────────────────────

  List<Widget> _privacy(BuildContext context) => [
        ParentComponent(
          featureKey: 'course_form.advanced',
          child: _card(WzHead(icon: Icons.shield_outlined, title: 't1_wz_privacy'.tr), [CfPrivacyField(draft: draft)]),
        ),
        ParentComponent(
          featureKey: 'course_form.advanced',
          // Tea1Wizard: the question at the start, a compact stepper at the end
          child: _card(WzHead(icon: Icons.schedule_rounded, title: 't1_wz_hours'.tr), [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.md,
              runSpacing: AppSpace.sm,
              children: [
                Text('t1_wz_hours_q'.tr, style: AppType.meta(context)),
                CfHoursField(draft: draft, compact: true),
              ],
            ),
          ]),
        ),
        if (CfLevelTagsFields.show(context, draft))
          ParentComponent(
            featureKey: 'course_form.advanced',
            child: ParentComponent(
              featureKey: 'course_form.relations',
              child: _card(WzHead(icon: Icons.sell_outlined, title: 't1_wz_level_words'.tr), [const CfLevelTagsFields()]),
            ),
          ),
        ParentComponent(
          featureKey: 'course_form.advanced',
          child: ParentComponent(
            featureKey: 'course_form.relations',
            child: _card(WzHead(icon: Icons.route_rounded, title: 't1_wz_path'.tr), [CfPathFields(onOpenPath: actions.openPath)]),
          ),
        ),
      ];

  // ── more options · weekly schedule ─────────────────────────────────────────

  List<Widget> _schedule(BuildContext context, CourseFormProvider p) {
    final slots = wizardSlots(p);
    final days = <(String, String?)>[
      for (final w in recurrenceWeekOrder())
        (
          recurrenceDayName(w),
          () {
            for (final s in slots) {
              if (s.day == kDayOrder[w]) return AppTime.clock(s.start);
            }
            return null;
          }(),
        ),
    ];
    final c = context.colors;
    return [
      ParentComponent(
        featureKey: 'course_form.advanced',
        child: ParentComponent(
          featureKey: 'course_details.schedule',
          child: _card(
            WzHead(
              icon: Icons.calendar_month_outlined,
              title: 't1_wz_weekly'.tr,
              trailing: AppButton.primary(key: const ValueKey('wizard.slot.new'), label: 't1_wz_add_slot'.tr, icon: Icons.add_rounded, size: AppButtonSize.sm, onPressed: actions.addSlot),
            ),
            [
              DlBannerNote(text: 't1_wz_repeat_note'.tr),
              const SizedBox(height: AppSpace.md),
              WzWeekStrip(days: days),
              const SizedBox(height: AppSpace.lg),
              Row(children: [
                Icon(Icons.format_list_bulleted_rounded, size: AppIconSize.md, color: AppAreaScope.of(context).ink),
                const SizedBox(width: AppSpace.xs),
                Flexible(child: Text('${'t1_wz_slots'.tr} (${appNumber(slots.length)})', style: AppType.section(context))),
              ]),
              const SizedBox(height: AppSpace.sm),
              if (slots.isEmpty)
                Container(
                  padding: AppSpace.card,
                  decoration: BoxDecoration(
                    color: c.inputBg,
                    borderRadius: BorderRadius.circular(AppRadius.tile),
                    border: Border.all(color: c.kit.line, width: AppBorder.strong),
                  ),
                  child: Text('t1_wz_no_slots'.tr, style: AppType.meta(context)),
                )
              else
                for (var i = 0; i < slots.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpace.sm),
                  WzSlotRow(
                    key: ValueKey('wizard.slot.$i'),
                    day: wizardDayName(slots[i].day),
                    range: wizardRange(slots[i].start, slots[i].end),
                    length: '${'t1_wz_class'.tr} ${weeklySlotMinutesText(wizardMinutes(slots[i].start, slots[i].end))}',
                    onEdit: () => actions.editSlot(i),
                    onDelete: () => actions.deleteSlot(i),
                  ),
                ],
              if (p.deliveryMode != 'in_person') ...[
                const SizedBox(height: AppSpace.lg),
                WzMeetingsChoice(auto: p.autoMeetings, hasSlots: slots.isNotEmpty, onChanged: p.setAutoMeetings),
              ],
            ],
          ),
        ),
      ),
    ];
  }

  // ── more options · video, certificate and extras ───────────────────────────

  /// Two sections side by side on a wide card (Tea1Wizard extras), one under the other on a phone; a section whose
  /// kill switch is off leaves its partner alone.
  Widget _pair(Widget a, Widget b) {
    final shown = [a, b].where((w) => !_hidden(w)).toList();
    if (shown.length < 2) return shown.isEmpty ? const SizedBox.shrink() : shown.first;
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < WzThree.from) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          shown[0],
          const WzDashedRule(),
          shown[1],
        ]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: shown[0]),
        const SizedBox(width: AppSpace.lg),
        Expanded(child: shown[1]),
      ]);
    });
  }

  /// A list the teacher builds: its rows with a remove ×, then the dashed "+ Add …" button.
  List<Widget> _list(BuildContext context, {required IconData icon, required List<String> items, required String add, required Key addKey, required VoidCallback onAdd, required ValueChanged<int> onRemove}) => [
        for (var i = 0; i < items.length; i++) ...[
          WzItemRow(icon: icon, text: items[i], onRemove: () => onRemove(i)),
          const SizedBox(height: AppSpace.sm),
        ],
        WzAddButton(key: addKey, label: add, onTap: onAdd),
      ];

  List<Widget> _extras(BuildContext context, CourseFormProvider p) => [
        _pair(
          ParentComponent(
            featureKey: 'course_form.optional',
            child: _card(WzHead(icon: Icons.play_arrow_rounded, title: 't1_wz_video'.tr), [
              // Course reel (عرض أولي): an optional intro video shown instead of the course image on the course profile.
              CourseReelField(controller: draft.reelCtrl, posterUrl: draft.logoBytes != null ? null : draft.coverUrl),
            ]),
          ),
          ParentComponent(
            featureKey: 'course_form.optional',
            child: _card(
              WzHead(
                icon: Icons.workspace_premium_outlined,
                title: 't1_wz_cert'.tr,
                note: 't1_wz_optional_word'.tr,
              ),
              [
                ParentComponent(
                  featureKey: 'course_details.certificates',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    WzCertPreview(
                      title: p.form.certificates.isEmpty ? 't1_wz_cert_default'.tr : p.form.certificates.first,
                      course: draft.titleAr.text.trim().isNotEmpty && AppConfig.lang == 'ar' ? draft.titleAr.text.trim() : draft.titleEn.text.trim(),
                    ),
                    const SizedBox(height: AppSpace.md),
                    ..._list(
                      context,
                      icon: Icons.workspace_premium_rounded,
                      items: p.form.certificates,
                      add: 't1_wz_add_cert'.tr,
                      addKey: const ValueKey('wizard.cert.add'),
                      onAdd: () => addItemDialog('add_certificate'.tr, p.addFormCertificate, context),
                      onRemove: p.removeFormCertificate,
                    ),
                  ]),
                ),
                const SizedBox(height: AppSpace.sm),
                const ParentComponent(featureKey: 'course_form.certificate_template', child: CfCertificateDesignsLink()),
              ],
            ),
          ),
        ),
        _pair(
          ParentComponent(
            featureKey: 'course_form.optional',
            child: ParentComponent(
              featureKey: 'course_details.tools',
              child: _card(WzHead(icon: Icons.tune_rounded, title: 'tools_section'.tr), _list(
                context,
                icon: Icons.check_rounded,
                items: p.form.tools,
                add: 't1_wz_add_tool'.tr,
                addKey: const ValueKey('wizard.tool.add'),
                onAdd: () => addItemDialog('add_tool'.tr, p.addFormTool, context),
                onRemove: p.removeFormTool,
              )),
            ),
          ),
          ParentComponent(
            featureKey: 'course_form.optional',
            child: ParentComponent(
              featureKey: 'course_details.prerequisites',
              child: _card(WzHead(icon: Icons.layers_outlined, title: 't1_wz_prereqs'.tr), _list(
                context,
                icon: Icons.menu_book_outlined,
                items: p.form.prerequisites,
                add: 't1_wz_add_prereq'.tr,
                addKey: const ValueKey('wizard.prereq.add'),
                onAdd: () => addItemDialog('add_prerequisite'.tr, p.addFormPrerequisite, context),
                onRemove: p.removeFormPrerequisite,
              )),
            ),
          ),
        ),
      ];

  // ── 4 · review and publish (the packages flow) ─────────────────────────────

  List<Widget> _reviewPackages(BuildContext context, CourseFormProvider p) {
    final f = flow!;
    final more = <(WizardMore, List<Widget>)>[
      (WizardMore.privacy, _privacy(context)),
      // D-3100: a course sold by package never holds weekly times (each package has its own, shown above)
      (WizardMore.extras, _extras(context, p)),
    ].where((m) => m.$2.any((w) => !_hidden(w))).toList();
    final ar = AppConfig.lang == 'ar';
    final hasOpen = f.openCount > 0;
    final typeText = p.deliveryMode == 'in_person'
        ? ''
        : switch (p.teachingType) {
            'live' => ar ? 'مباشر' : 'Live',
            'recorded' => ar ? 'مسجّل' : 'Recorded',
            _ => ar ? 'مباشر ومسجّل' : 'Live and recorded',
          };
    final how = [if (typeText.isNotEmpty) typeText, wizardPlaceText(p)].join(' · ');
    return [
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(header: true, child: Text('t1_wz_review_title'.tr, style: AppType.section(context))),
        const SizedBox(height: AppSpace.md),
        WzSummaryRow(
          key: const ValueKey('wizard.review.basics'),
          icon: CourseWizardStep.basics.icon,
          label: CourseWizardStep.basics.label,
          text: () {
            final t = wizardSummary(CourseWizardStep.basics, draft, p);
            return t.isEmpty ? 't1_wz_none'.tr : t;
          }(),
          ok: draft.hasBasics && p.subjectTargetsValid,
          onEdit: () => actions.goTo(CourseWizardStep.basics),
        ),
        const SizedBox(height: AppSpace.sm),
        WzSummaryRow(
          key: const ValueKey('wizard.review.audience'),
          icon: CourseWizardStep.audience.icon,
          label: CourseWizardStep.audience.label,
          text: how,
          // nothing is owed here: the course says only how it is taught, each package says where
          ok: true,
          onEdit: () => actions.goTo(CourseWizardStep.audience),
        ),
        const SizedBox(height: AppSpace.sm),
        WzSummaryRow(
          key: const ValueKey('wizard.review.pricing'),
          icon: Icons.inventory_2_outlined,
          label: ar ? 'الباقات' : 'Packages',
          text: packagesFlowSummary(f.packages),
          ok: hasOpen,
          onEdit: () => actions.goTo(CourseWizardStep.pricing),
        ),
        // D-3100: the times belong to each package; the review lists them, one row per package
        for (final pk in f.packages) ...[
          const SizedBox(height: AppSpace.xs),
          PackageMiniRow(key: ValueKey('wizard.review.package.${pk.id}'), package: pk, onEdit: f.onEdit == null ? null : () => f.onEdit!(pk)),
        ],
        if (!hasOpen) ...[
          const SizedBox(height: AppSpace.sm),
          WzNote(
              key: const ValueKey('wizard.review.nopackage'),
              text: f.packages.isEmpty
                  ? (ar ? 'باقي خطوة وحدة: أضف باقة عشان تقدر تنشر دورتك.' : 'One step left: add a package so you can publish your course.')
                  : (ar ? 'الدورة ما تنشر إلا ومعها باقة مفتوحة وحدة على الأقل.' : 'The course is not published until it has at least one open package.')),
        ],
      ]),
      if (more.isNotEmpty)
        Column(key: const ValueKey('wizard.more'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          WzHead(icon: Icons.tune_rounded, title: 'th_wz_more'.tr, note: 't1_wz_optional_word'.tr),
          const SizedBox(height: AppSpace.xxs),
          Text('th_wz_more_hint'.tr, style: AppType.meta(context)),
          const SizedBox(height: AppSpace.md),
          for (final (i, (m, cards)) in more.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpace.sm),
            WzFold(
              key: ValueKey('wizard.more.${m.name}'),
              icon: m.icon,
              title: m.label,
              summary: wizardMoreSummary(m, draft, p),
              open: draft.openMore.contains(m),
              warn: wizardMoreIssue(m, draft) != null,
              onToggle: () {
                if (!draft.openMore.remove(m)) draft.openMore.add(m);
                draft.touch();
              },
              child: _sections(cards),
            ),
          ],
        ]),
      // a published course can be taken back to a draft here
      if (draft.isEdit && draft.isPublished)
        ParentComponent(
          featureKey: 'course_form.publish_status',
          child: CfStatusCard(isPublished: draft.isPublished, isLoading: draft.statusLoading, onToggle: actions.toggleStatus),
        ),
      if (draft.isEdit && draft.isPublished)
        CourseProgressStatusCard(status: draft.progressStatus, isLoading: draft.progressStatusLoading, onChanged: actions.changeProgress),
    ];
  }

  // ── 4 · review and publish ─────────────────────────────────────────────────

  List<Widget> _review(BuildContext context, CourseFormProvider p) {
    final ready = wizardReadiness(draft, p);
    final n = ready.where((e) => e).length;
    final oks = <CourseWizardStep, bool>{
      CourseWizardStep.basics: ready[0],
      CourseWizardStep.audience: ready[2],
      CourseWizardStep.pricing: ready[1],
    };
    // the folded cards, each with the sections it holds (a card whose every section is switched off is left out)
    final more = <(WizardMore, List<Widget>)>[
      (WizardMore.privacy, _privacy(context)),
      // D-3100: the weekly times stay only on a legacy course that already has them
      if (wizardKeepsSchedule(draft, p)) (WizardMore.schedule, _schedule(context, p)),
      (WizardMore.extras, _extras(context, p)),
    ].where((m) => m.$2.any((w) => !_hidden(w))).toList();
    return [
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Semantics(header: true, child: Text('t1_wz_review_title'.tr, style: AppType.section(context)))),
          const SizedBox(width: AppSpace.xs),
          AppStatusBadge(
            key: const ValueKey('wizard.ready'),
            label: appDigits('${'t1_wz_ready'.tr} $n ${'t1_wz_of'.tr} ${ready.length}'),
            tone: n == ready.length ? AppTone.success : AppTone.warning,
          ),
        ]),
        const SizedBox(height: AppSpace.xs),
        Text(wizardDeliveryLine(p), key: const ValueKey('wizard.review.line'), style: AppType.meta(context)),
        const SizedBox(height: AppSpace.md),
        for (final s in CourseWizardStep.values.where((s) => s != CourseWizardStep.review)) ...[
          if (s != CourseWizardStep.basics) const SizedBox(height: AppSpace.sm),
          WzSummaryRow(
            key: ValueKey('wizard.review.${s.name}'),
            icon: s.icon,
            label: s.label,
            text: () {
              final t = wizardSummary(s, draft, p);
              return t.isEmpty ? 't1_wz_none'.tr : t;
            }(),
            ok: oks[s],
            onEdit: () => actions.goTo(s),
          ),
        ],
      ]),
      if (more.isNotEmpty)
        Column(key: const ValueKey('wizard.more'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          WzHead(icon: Icons.tune_rounded, title: 'th_wz_more'.tr, note: 't1_wz_optional_word'.tr),
          const SizedBox(height: AppSpace.xxs),
          Text('th_wz_more_hint'.tr, style: AppType.meta(context)),
          const SizedBox(height: AppSpace.md),
          for (final (i, (m, cards)) in more.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpace.sm),
            WzFold(
              key: ValueKey('wizard.more.${m.name}'),
              icon: m.icon,
              title: m.label,
              summary: wizardMoreSummary(m, draft, p),
              open: draft.openMore.contains(m),
              warn: wizardMoreIssue(m, draft) != null,
              onToggle: () {
                if (!draft.openMore.remove(m)) draft.openMore.add(m);
                draft.touch();
              },
              child: _sections(cards),
            ),
          ],
        ]),
      // a new course: whether the last button publishes it or keeps it as a draft
      if (!draft.isEdit)
        ParentComponent(
          featureKey: 'course_form.publish_status',
          child: CfStatusCard(
            isPublished: draft.publishNew,
            isLoading: false,
            onToggle: () {
              draft.publishNew = !draft.publishNew;
              draft.touch();
            },
          ),
        ),
      // edit mode: publish / progress status stay visible
      if (draft.isEdit) ...[
        ParentComponent(
          featureKey: 'course_form.publish_status',
          child: CfStatusCard(isPublished: draft.isPublished, isLoading: draft.statusLoading, onToggle: actions.toggleStatus),
        ),
        CourseProgressStatusCard(status: draft.progressStatus, isLoading: draft.progressStatusLoading, onChanged: actions.changeProgress),
      ],
    ];
  }
}

/// The soft note under a card head (the schedule's "repeats every week").
class DlBannerNote extends StatelessWidget {
  const DlBannerNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    return Container(
      padding: AppSpace.card,
      decoration: BoxDecoration(color: wzSoft(context), borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.sync_rounded, size: AppIconSize.md, color: set.ink),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(text, style: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w500))),
      ]),
    );
  }
}

/// "How a student sees the price": the default plan after the discount, the price before it, the discount tag, and
/// one line with the plan, when the discount ends and the other plans.
class WzPriceSeen extends StatelessWidget {
  const WzPriceSeen({super.key, required this.draft});

  final CourseFormDraft draft;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = context.watch<CourseFormProvider>();
    final (now, before, _) = wizardPreviewPrice(draft, p);
    final dp = double.tryParse(draft.discountPercent.text);
    final hasDiscount = before != null && dp != null;
    return Container(
      key: const ValueKey('wizard.price_seen'),
      width: double.infinity,
      padding: AppSpace.card,
      decoration: BoxDecoration(
        color: c.inputBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
          Text(now ?? 't1_wz_no_price'.tr, style: AppType.headline(context)),
          if (hasDiscount) Text(before, style: AppType.body(context).copyWith(color: c.textMedium, decoration: TextDecoration.lineThrough)),
          if (hasDiscount) TeaTag('${'t1_wz_discount'.tr} ${appPercent(dp, decimals: 2)}', tone: c.kit.error),
        ]),
        if (now != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(wizardPriceLine(draft, p), style: AppType.meta(context)),
        ],
      ]),
    );
  }
}

/// "On the home page": the switch that puts the price seal on the course's card in the student home, and that card
/// as the home draws it, the seal on or off as the switch says.
class WzHomePrice extends StatelessWidget {
  const WzHomePrice({super.key, required this.draft});

  final CourseFormDraft draft;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CourseFormProvider>();
    final (amount, original) = wizardSealPrice(draft, p);
    final on = draft.showPriceHome;
    final teacher = Provider.of<MyAuthProvider?>(context)?.currentUser?.name ?? '';
    final ticket = WzHomeTicketPreview(
      subjectKey: wizardSubjectKey(draft, p),
      title: wizardTitle(draft),
      teacher: teacher,
      showSeal: on,
      amount: amount,
      original: original,
      currency: p.selectedCurrency,
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppSwitchTile(
        key: const ValueKey('wizard.price_home'),
        title: 'th_wz_home_switch'.tr,
        subtitle: 'th_wz_home_switch_sub'.tr,
        value: on,
        onChanged: (v) {
          draft.showPriceHome = v;
          draft.touch();
        },
      ),
      const SizedBox(height: AppSpace.sm),
      // a slice of the student's home: the soft page colour, the card on it, and one line on what the student sees
      Container(
        key: const ValueKey('wizard.home_preview'),
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.md),
        decoration: BoxDecoration(color: wzSoft(context), borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: LayoutBuilder(builder: (context, box) {
          final words = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('th_wz_home_preview'.tr, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.xxs),
            AnimatedSwitcher(
              duration: AppMotion.of(context).fast,
              child: Text(
                on ? (amount <= 0 ? 'th_wz_home_on_free'.tr : 'th_wz_home_on'.tr) : 'th_wz_home_off'.tr,
                key: ValueKey('$on${amount <= 0}'),
                style: AppType.meta(context),
              ),
            ),
          ]);
          // the card beside its words when there is room for both, the card above them on a phone
          if (box.maxWidth < MediaQuery.textScalerOf(context).scale(StuHome.ticketW * 2.4)) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Center(child: ticket),
              const SizedBox(height: AppSpace.md),
              words,
            ]);
          }
          return Row(children: [ticket, const SizedBox(width: AppSpace.xl), Expanded(child: words)]);
        }),
      ),
    ]);
  }
}

/// Under the weekly times of a remote or mixed course: recurring meetings made for every slot (recommended: one fixed
/// link per slot, the students invited by themselves) or each class started by hand from Go live. With no slot yet,
/// one line says a slot turns the meetings on.
class WzMeetingsChoice extends StatelessWidget {
  const WzMeetingsChoice({super.key, required this.auto, required this.hasSlots, required this.onChanged});

  final bool auto, hasSlots;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(key: const ValueKey('wizard.meetings'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      WzOption(
        key: const ValueKey('wizard.meetings.auto'),
        selected: auto,
        title: 'r2_wz_meet_auto'.tr,
        subtitle: 'r2_wz_meet_auto_sub'.tr,
        icon: Icons.auto_awesome_outlined,
        onTap: () => onChanged(true),
        child: AppStatusBadge(label: 'r2_wz_recommended'.tr, tone: AppTone.success),
      ),
      const SizedBox(height: AppSpace.sm),
      WzOption(
        key: const ValueKey('wizard.meetings.manual'),
        selected: !auto,
        title: 'r2_wz_meet_manual'.tr,
        onTap: () => onChanged(false),
      ),
      if (!hasSlots) ...[
        const SizedBox(height: AppSpace.sm),
        Text('r2_wz_meet_no_slot'.tr, key: const ValueKey('wizard.meetings.no_slot'), style: AppType.meta(context)),
      ],
    ]);
  }
}
