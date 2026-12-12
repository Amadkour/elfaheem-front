/// enrollment_screen.dart — single-course enrollment / payment.
///
/// Full width under the course's hero; on the wide layout the card has two columns.
/// STC Pay and bank transfer are gone; what's left is saved cards (Moyasar),
/// a new card, and free enrollment.
library;

import 'package:flutter_education_app/design/app_badges.dart' show AppStatusBadge, AppTone, appInkOn, appTintOn;
import 'package:flutter_education_app/design/app_tabs.dart';
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppCard, AppListSkeleton, AppNeedsConnection;
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart' show offlineReadsOnline;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase, AppPressScale;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuRules;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/design/app_hero.dart' show AppHero;
import 'package:flutter/services.dart';
import 'package:flutter_education_app/features/payments/enrollment/saved_cards/saved_payment_models.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_provider.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_widgets.dart';
import 'package:flutter_education_app/features/rewards/coupon_field.dart';
import 'package:flutter_education_app/features/rewards/rewards_models.dart' show CouponTarget;
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/notify_me.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/booking/booking_parts.dart' show BkTicket;


class EnrollmentScreen extends StatelessWidget {
  final CourseModel course;

  const EnrollmentScreen({super.key, required this.course});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Created here (not in a State above it) so the provider is in scope
        // for everything below; the load starts after the first frame.
        ChangeNotifierProvider(
          create: (_) => EnrollmentProvider(course)..scheduleInitialLoad(),
        ),
      ],
      child: const _EnrollView(),
    );
  }
}

// ── Step switcher ─────────────────────────────────────────────────────────────

class _EnrollView extends StatelessWidget {
  const _EnrollView();

  @override
  Widget build(BuildContext context) {
    final enroll = context.watch<EnrollmentProvider>();
    final courseTitle = (AppConfig.lang == 'ar' ? enroll.course.titleAr : enroll.course.titleEn) ?? '';
    Widget hero(String kicker) => enrollResultHero(kicker: kicker, course: courseTitle, teacher: enroll.course.teacher?.name);

    final paidFull = enroll.seatRefusal == SeatRefusal.paidInReview; // the money is with us: never a failure

    return ValueListenableBuilder<bool>(
      valueListenable: offlineReadsOnline(),
      builder: (context, online, _) => EnrollScaffold(
      child: enroll.isLoading
          ? const AppListSkeleton(items: 4)
          // the checkout could not load its methods and the app is offline (QA_PHASE7 W-4): say so, never skeletons
          : !online && enroll.gateway == null && enroll.step == EnrollStep.method
          ? Column(children: [
              enrollAppBar('complete_payment_title'.tr),
              Expanded(child: AppNeedsConnection(onRetry: enroll.prepareMethodStep)),
            ])
          : switch (enroll.step) {
              EnrollStep.method => const _MethodStep(key: ValueKey('method')),
              EnrollStep.verifying => PaymentVerifyingView(
                key: const ValueKey('verifying'),
                hero: hero('sd_enroll_kicker'.tr),
              ),
              EnrollStep.pending => PaymentResultView(
                key: const ValueKey('pending'),
                kind: ResultKind.pending,
                hero: hero('sc_enroll_k_pending'.tr),
                title: paidFull
                    ? 'u6_paid_full_title'.tr
                    : enroll.pendingIsManualReview
                    ? ResultCopy.pendingReviewTitle
                    : ResultCopy.pendingTitle,
                message: paidFull
                    ? 'u6_paid_full_body'.tr
                    : enroll.pendingIsManualReview
                    ? ResultCopy.pendingReviewMessage
                    : ResultCopy.pendingMessage,
                icon: paidFull ? Icons.verified_outlined : null,
                steps: !paidFull && enroll.pendingIsManualReview ? const ReceiptReviewSteps(bare: true) : null,
                heading: 'c1_en_got_receipt'.tr,
                facts: !paidFull && enroll.pendingIsManualReview ? EnrollReviewFacts(enroll: enroll, readOnly: true) : null,
                amount: enrollAmountText(enroll),
                primaryLabel: 'back_to_home'.tr,
                onPrimary: () => popToHome(context),
                // Manual-transfer review only: let the student withdraw the
                // pending proof and go send a corrected one right away, instead
                // of waiting for the teacher to reject it first.
                secondaryLabel: !paidFull && enroll.pendingIsManualReview
                    ? 'resend_transfer_request'.tr
                    : null,
                // The old proof is withdrawn when the new one is submitted
                // (TransferPaymentProvider.submit), so just go back to the picker.
                onSecondary: () async {
                  await enroll.prepareMethodStep();
                  enroll.setStep(EnrollStep.method);
                },
              ),
              EnrollStep.success => PaymentResultView(
                key: const ValueKey('success'),
                kind: ResultKind.success,
                hero: hero('sc_enroll_k_ok'.tr),
                title: 'enroll_success_title'.tr,
                message: 'enroll_success_message'.tr,
                next: EnrollNext(
                  first: enroll.firstClass,
                  teacher: enroll.course.teacher?.name,
                  course: courseTitle,
                  live: enroll.course.type == 'live',
                ),
                primaryLabel: 'start_learning_now'.tr,
                onPrimary: () => popToHome(context),
              ),
              EnrollStep.failed => PaymentResultView(
                key: const ValueKey('failed'),
                kind: ResultKind.failed,
                hero: hero('sc_enroll_k_pending'.tr),
                title: enroll.refused
                    ? 'enroll_refused_title'.tr
                    : enroll.manualTransferRejected
                        ? ResultCopy.rejectedTitle
                        : ResultCopy.failedTitle,
                icon: enroll.refused ? Icons.group_outlined : null,
                facts: enroll.manualTransferRejected && !enroll.refused ? EnrollReviewFacts(enroll: enroll, readOnly: true) : null,
                amount: enrollAmountText(enroll),
                message: enroll.failureReason ?? ResultCopy.failedFallback,
                // a refusal (403) can never succeed on retry: back to the course instead
                primaryLabel: enroll.refused
                    ? 'enroll_refused_back'.tr
                    : enroll.manualTransferRejected
                        ? 'resend_transfer_request'.tr
                        : 'try_again_payment'.tr,
                onPrimary: enroll.refused ? () => Navigator.of(context).maybePop() : enroll.backToMethod,
                secondaryLabel: 'back_to_home'.tr,
                onSecondary: () => popToHome(context),
              ),
            },
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Method step
// ═════════════════════════════════════════════════════════════════════════════

class _MethodStep extends StatelessWidget {
  const _MethodStep({super.key});

  @override
  Widget build(BuildContext context) {
    final enroll = context.watch<EnrollmentProvider>();
    final quote = enroll.quote;

    final label = enroll.isFree ? 'enroll_free_now'.tr : (quote == null ? 'continue'.tr : 'c1_en_confirm_pay'.tr);
    final onConfirm = enroll.canConfirm ? () => enroll.confirm(context) : null;
    final full = enroll.optionsLoaded && enroll.isFull;
    final recorded = enroll.classFacts?.recordedLessons ?? 0;
    final teacher = enroll.course.teacher;
    final sub = [
      if (teacher != null) 'sd13_enroll_with'.tr.replaceAll('{teacher}', teacher.name),
      if (recorded > 0)
        countText(recorded, ar1: 'درس مسجّل واحد', ar2: 'درسان مسجّلان', arFew: '{n} دروس مسجّلة', arMany: '{n} درسًا مسجّلًا', en1: '1 recorded lesson', en: '{n} recorded lessons'),
    ];
    final action = EnrollInlineAction(
      label: enroll.isFree || quote == null ? label : '$label ${enrollMoney(quote.total, enroll.currencySymbol)}',
      loading: enroll.isLoading,
      onTap: onConfirm,
    );

    return Center(
      child: Column(
        children: [
          enrollAppBar(
            enroll.isFree
                ? 'enroll_course_title'.tr
                : 'complete_payment_title'.tr,
          ),
          Expanded(
            // redesign S-D (Stu2Money `screen=enroll`): "تشترك الحين في" + the course on the money hero, the review
            // card riding up over it
            child: SdHeroList(
              hero: AppHero(
                kicker: 'sd_enroll_kicker'.tr,
                title: (AppConfig.lang == 'ar' ? enroll.course.titleAr : enroll.course.titleEn) ?? '',
                subtitle: sub.isEmpty ? null : sub.join(AppConfig.lang == 'ar' ? '، ' : ', '),
                leading: EnrollBook(name: (AppConfig.lang == 'ar' ? enroll.course.titleAr : enroll.course.titleEn) ?? ''),
              ),
              width: AppWidth.wide,
                children: [
                  if (!enroll.optionsLoaded)
                    const Padding(
                      padding: EdgeInsets.only(top: AppSpace.lg),
                      child: AppListSkeleton(items: 3, padding: EdgeInsets.zero),
                    )
                  else if (full)
                    EnrollFullCard(
                      message: enroll.seatRefusal == SeatRefusal.full ? 'u6_course_full_body'.tr : null,
                      facts: EnrollReviewFacts(enroll: enroll, readOnly: true),
                      notify: NotifyMeButton(
                          kind: NotifyMeKind.courseSeat, targetId: int.tryParse(enroll.course.id), label: 'w3_notify_seat'.tr, expand: true),
                    )
                  else if (enroll.isFree)
                    _FreeCard(enroll: enroll, action: action)
                  else
                    _CheckoutCard(action: action),
                ],
            ),
          ),
          if (!full) EnrollConfirmBar(
            label: label,
            loading: enroll.isLoading,
            onTap: onConfirm,
            amountLabel: enroll.isFree ? (AppConfig.lang == 'ar' ? enroll.course.titleAr : enroll.course.titleEn) : 'sd13_kv_amount'.tr,
            amount: enroll.isFree ? 'c1_en_no_fees'.tr : enrollAmountText(enroll),
          ),
        ],
      ),
    );
  }
}

/// No place in the course now: its facts, and "tell me when a place opens" instead of paying.
class EnrollFullCard extends StatelessWidget {
  const EnrollFullCard({super.key, required this.facts, required this.notify, this.message});

  /// After a refused checkout: that nothing was charged.
  final String? message;

  final Widget facts, notify;

  @override
  Widget build(BuildContext context) => AppCard(
        key: const ValueKey('enroll.full'),
        child: EnrollColumns(
          main: facts,
          side: EnrollNote(
            icon: Icons.group_outlined,
            tone: context.colors.kit.warn,
            title: 'w3_full_title'.tr,
            message: message ?? 'w3_full_body'.tr,
            child: notify,
          ),
        ),
      );
}

/// After a paid enrolment (Stu2Money state=ok): the first class as a ticket, then where the course is now.
class EnrollNext extends StatelessWidget {
  const EnrollNext({super.key, this.first, this.teacher, this.course = '', this.live = false});

  final FirstClass? first;
  final String? teacher;
  final String course;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final f = first;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (f != null) ...[
        BkTicket(
          key: const ValueKey('enroll.firstClass'),
          label: 'w3_first_class'.tr,
          time: f.end == null ? AppTime.time(f.start) : '${AppTime.time(f.start)} – ${AppTime.time(f.end!)}',
          teacher: teacher ?? course,
          meta: f.minutes == null ? course : '$course${AppConfig.lang == 'ar' ? '، ' : ', '}${enrollMinutes(f.minutes!)}',
          month: AppTime.date(f.start, pattern: 'MMM'),
          day: AppTime.date(f.start, pattern: 'd'),
          weekday: AppTime.date(f.start, pattern: 'EEEE'),
        ),
        const SizedBox(height: AppSpace.sm),
      ],
      StuRules(items: [
        (icon: Icons.menu_book_outlined, text: 'c1_en_in_courses'.tr),
        if (live || f != null) (icon: Icons.calendar_month_outlined, text: 'c1_en_in_schedule'.tr),
      ]),
    ]);
  }
}

// ── Shared helpers ────────────────────────────────────────────────────────────

String enrollMinutes(int n) => countText(n, ar1: 'دقيقة واحدة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes');

/// How the course is taught, as the review's rows: only what the server knows.
List<(String, String)> classFactRows(ClassFacts f) {
  final way = switch (f.deliveryMode) { 'online' => 'w3_way_online', 'in_person' => 'w3_way_onsite', 'both' => 'w3_way_hybrid', _ => null };
  final kind = switch (f.classType) { 'individual' => 'w3_class_one', 'group' => 'w3_class_group', _ => null };
  // the days that share a time go together ("Sunday and Tuesday, 5:00 – 6:00 PM")
  final byTime = <String, List<String>>{};
  for (final s in f.schedule) {
    final days = byTime.putIfAbsent(AppTime.clockRange(s.start, s.end), () => []);
    final n = const ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'].indexOf(s.day);
    final day = n < 0 ? s.day : AppTime.wall(DateTime(2024, 1, 1 + n), pattern: 'EEEE'); // 1 January 2024 is a Monday
    if (!days.contains(day)) days.add(day);
  }
  final ar = AppConfig.lang == 'ar';
  return [
    if (way != null && f.schedule.isNotEmpty) ('w3_way'.tr, way.tr),
    if (kind != null && f.schedule.isNotEmpty) ('w3_class_kind'.tr, kind.tr),
    if (byTime.isNotEmpty)
      ('w3_times'.tr, [for (final e in byTime.entries) '${e.value.join(ar ? ' و' : ' and ')}${ar ? '، ' : ', '}${e.key}'].join('\n')),
    if (f.minutes != null) ('w3_class_length'.tr, enrollMinutes(f.minutes!)),
  ];
}

/// What this enrolment costs, in the app's digits; null before the price is known.
String? enrollAmountText(EnrollmentProvider enroll) {
  final v = enroll.quote?.total ?? enroll.selectedOption?.finalPrice;
  return v == null ? null : enrollMoney(v, enroll.currencySymbol);
}

/// A free course (Stu2Money state=free): the facts with "No fees", and the mint note beside them.
class _FreeCard extends StatelessWidget {
  const _FreeCard({required this.enroll, required this.action});

  final EnrollmentProvider enroll;
  final Widget action;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('c1_en_free_head'.tr, style: AppType.pageTitle(context)),
          const SizedBox(height: AppSpace.md),
          EnrollColumns(
            main: EnrollReviewFacts(enroll: enroll, readOnly: true),
            side: EnrollNote(
              icon: Icons.card_giftcard_rounded,
              tone: context.colors.kit.ok,
              title: 'free_course_banner_title'.tr,
              message: 'free_banner_subtitle'.tr,
            ),
          ),
          action,
        ]),
      );
}

class _RadioDot extends StatelessWidget {
  final bool selected;

  const _RadioDot({required this.selected});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedContainer(
      duration: AppMotion.of(context).fast,
      curve: AppEase.out,
      width: AppIconSize.lg,
      height: AppIconSize.lg,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? c.kit.hotB : c.divider, width: AppBorder.focus),
      ),
      child: selected ? Container(width: AppSpace.sm, height: AppSpace.sm, decoration: BoxDecoration(shape: BoxShape.circle, color: c.kit.hotB)) : null,
    );
  }
}

// ── The review card ───────────────────────────────────────────────────────────


/// Stu2Money `screen=enroll`: "راجع اشتراكك" — the plan pill, the rows of what is bought, the amount with its
/// "التفاصيل" chip, then the payment card (wide: beside it) and the coupon.
class _CheckoutCard extends StatelessWidget {
  const _CheckoutCard({required this.action});

  final Widget action;

  @override
  Widget build(BuildContext context) {
    final enroll = context.watch<EnrollmentProvider>();
    final review = EnrollReviewFacts(enroll: enroll);
    const pay = _PaymentCard();
    final coupon = enroll.selectedManualMethod == null
        // Games v3: one coupon off the plan price (card / wallet; a transfer goes without one)
        ? CouponField(
            key: const ValueKey('enroll.coupon'),
            target: CouponTarget.course,
            targetId: int.tryParse(enroll.course.id),
            plan: enroll.selectedPlan,
            enabled: !enroll.isLoading,
            onChanged: enroll.setCoupon,
          )
        : null;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('sd13_review_title'.tr, style: AppType.pageTitle(context)),
        const SizedBox(height: AppSpace.md),
        EnrollColumns(
          main: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            review,
            if (coupon != null) ...[const SizedBox(height: AppSpace.md), coupon],
          ]),
          side: pay,
        ),
        action,
      ]),
    );
  }
}

/// The frame of what is bought: the plan switch, the facts, the amount with its "Details" chip. [readOnly]: no switch
/// and no details (a receipt that waits or came back, a free course).
class EnrollReviewFacts extends StatefulWidget {
  final EnrollmentProvider enroll;
  final bool readOnly;

  const EnrollReviewFacts({super.key, required this.enroll, this.readOnly = false});

  @override
  State<EnrollReviewFacts> createState() => _EnrollReviewFactsState();
}

class _EnrollReviewFactsState extends State<EnrollReviewFacts> {
  /// null = the default: open when the quote carries VAT (the tax line is always on show), closed otherwise.
  bool? _openDetails;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enroll = widget.enroll;
    final details = !widget.readOnly && (_openDetails ?? (enroll.quote?.showVat ?? false));
    final options = widget.readOnly ? const <PriceOption>[] : enroll.priceOptions;
    final course = enroll.course;
    final sel = enroll.selectedOption;
    final index = options.indexWhere((o) => o.plan == enroll.selectedPlan);
    final facts = [
      ('sd13_kv_type'.tr, course.type == 'live' ? 'sd13_type_live'.tr : 'sd13_type_recorded'.tr),
      if (sel != null && !enroll.isFree) ('sd13_kv_access'.tr, PlanKeys.accessKey(sel.plan).tr),
      if (enroll.classFacts != null) ...classFactRows(enroll.classFacts!),
      if (course.teacher != null) ('w3_teacher'.tr, course.teacher!.name),
    ];
    final amount = enroll.isFree ? 'c1_en_no_fees'.tr : enrollAmountText(enroll);
    final hot = c.kit.hotTone;
    final box = EnrollFacts(key: const ValueKey('enroll.review'), children: [
      if (options.length > 1)
        Padding(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: AppTabs(
            expand: true,
            index: index < 0 ? 0 : index,
            onChanged: (i) => enroll.selectPlan(options[i].plan),
            items: [for (final o in options) AppTabItem(PlanKeys.titleKey(o.plan).tr)],
          ),
        ),
      for (final (i, f) in facts.indexed) EnrollFactRow(label: f.$1, value: f.$2, first: i == 0 && options.length < 2),
      if (amount != null)
        EnrollTotalRow(
          label: 'sd13_kv_amount'.tr,
          note: enroll.isFree ? null : 'sd13_vat_included'.tr,
          value: amount,
          end: widget.readOnly
              ? null
              : Semantics(
                  button: true,
                  expanded: details,
                  child: Material(
                    color: hot.tint,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      key: const ValueKey('enroll.details'),
                      customBorder: const StadiumBorder(),
                      onTap: () => setState(() => _openDetails = !details),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: AppTouch.min),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text('sd13_details'.tr, style: AppType.label(context).copyWith(color: hot.ink)),
                            const SizedBox(width: AppSpace.xxs),
                            Icon(details ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: AppIconSize.sm, color: hot.ink),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
    ]);
    return details
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [box, const SizedBox(height: AppSpace.xs), FeeBreakdownCard(quote: enroll.quote, currencySymbol: enroll.currencySymbol)])
        : box;
  }
}

/// "طريقة الدفع": the methods the app really offers, each a tile with its mark; a lock line under them.
class _PaymentCard extends StatelessWidget {
  const _PaymentCard();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _PaymentMethodPicker(),
        const SizedBox(height: AppSpace.xs),
        Row(children: [
          Icon(Icons.verified_user_outlined, size: AppIconSize.sm, color: c.success),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('sd13_secure_line'.tr, style: AppType.meta(context).copyWith(color: c.success))),
        ]),
      ]),
    );
  }
}

// ── Payment method picker ─────────────────────────────────────────────────────

class _PaymentMethodPicker extends StatelessWidget {
  const _PaymentMethodPicker();

  @override
  Widget build(BuildContext context) {
    final enroll = context.watch<EnrollmentProvider>();
    final g = enroll.gateway;
    // "New card" is selected only when neither a saved card nor a transfer method is.
    final newCardSelected =
        enroll.selectedCard == null &&
        enroll.selectedManualMethod == null &&
        enroll.selectedWallet == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: Text('payment_method'.tr, style: AppType.bodyStrong(context)),
        ),
        if (g == null || !g.anyMethodEnabled)
          _NoMethodsNotice(onRetry: enroll.prepareMethodStep)
        else ...[
          // Saved cards exactly as the backend returned them (only while card payments are open).
          for (final card in enroll.availableSavedCards)
            _MethodTile(
              selected: enroll.selectedCard?.id == card.id,
              icon: Icons.credit_card_rounded,
              iconColor: _brandColor(context, card.cardBrand?.apiKey),
              title: card.displayTitle,
              // Expiry, not CardBrand.feeLabel: that label is a hard-coded rate that drifts from the
              // admin-managed fees. The real fee of the selected card is in the server-quoted breakdown below.
              subtitle: card.displaySubtitle,
              badge: card.isDefault ? 'default_card_badge'.tr : null,
              onTap: () => enroll.selectSavedCard(card),
            ),
          if (g.cardEnabled)
            _MethodTile(
              selected: newCardSelected,
              icon: Icons.add_card_rounded,
              iconColor: context.colors.primary,
              // "مدى" only where the payer's country has it (RULES §3)
              title: (g.madaOffered ? 'new_card_title' : 'intl_new_card_title').tr,
              subtitle: (g.madaOffered ? 'new_card_subtitle' : 'intl_new_card_subtitle').tr,
              onTap: enroll.selectNewCard,
            ),
          // Apple Pay / Google Pay — only the ones the admin opened AND this device/gateway can use.
          for (final w in enroll.availableWallets)
            _MethodTile(
              selected: enroll.selectedWallet == w.type,
              icon: w.type == 'apple_pay'
                  ? Icons.apple
                  : Icons.account_balance_wallet_rounded,
              iconColor: w.type == 'apple_pay'
                  ? context.colors.textDark
                  : context.colors.primary,
              title:
                  g.labelFor(w.type) ??
                  (w.type == 'apple_pay' ? 'Apple Pay' : 'Google Pay'),
              subtitle: AppConfig.lang == 'ar'
                  ? 'ادفع بسرعة وأمان'
                  : 'Pay fast and securely',
              onTap: () => enroll.selectWallet(w.type),
            ),
          if (g.bankTransferEnabled)
            _MethodTile(
              selected: enroll.selectedManualMethod == 'bank_transfer',
              icon: Icons.account_balance_rounded,
              iconColor: context.colors.success,
              title: g.labelFor('bank_transfer') ?? 'transfer_bank_title'.tr,
              subtitle: 'bank_transfer_subtitle'.tr,
              onTap: () => enroll.selectManualMethod('bank_transfer'),
            ),
          if (g.instapayEnabled)
            _MethodTile(
              selected: enroll.selectedManualMethod == 'instapay',
              icon: Icons.qr_code_2_rounded,
              iconColor: context.colors.purple,
              title: g.labelFor('instapay') ?? 'transfer_instapay_title'.tr,
              subtitle: 'instapay_subtitle'.tr,
              onTap: () => enroll.selectManualMethod('instapay'),
            ),
        ],
      ],
    );
  }
}

/// Tile colour per card network: the networks' own brand colours (falls back to the theme's primary). These are
/// the networks' identities, not the app's palette, so they stay fixed in every theme.
Color _brandColor(BuildContext context, String? apiKey) => switch (apiKey?.toLowerCase()) {
  'mada' => const Color(0xFF0B8A4F),
  'visa' => const Color(0xFF1A1F71),
  'mastercard' || 'master' => const Color(0xFFEB001B),
  'amex' || 'american_express' => const Color(0xFF2E77BB),
  _ => context.colors.primary,
};

/// Shown when the admin has closed every method (or the config could not be loaded).
class _NoMethodsNotice extends StatelessWidget {
  final Future<void> Function() onRetry;

  const _NoMethodsNotice({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(
        children: [
          Icon(Icons.payments_outlined, size: AppIconSize.xl, color: c.textLight),
          const SizedBox(height: AppSpace.sm),
          Text(
            'payment_no_methods_available'.tr,
            style: AppType.body(context).copyWith(height: 1.6),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpace.xs),
          AppButton.ghost(label: 'retry'.tr, icon: Icons.refresh_rounded, onPressed: onRetry),
        ],
      ),
    );
  }
}

/// One way to pay: paper on a warm hairline, its mark in a tinted well; the chosen one carries the primary ring
/// and tint and a filled check at the end.
class _MethodTile extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final Color iconColor;
  final String title, subtitle;
  final String? badge;
  final VoidCallback onTap;

  const _MethodTile({
    required this.selected,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = AppMotion.of(context);
    final well = appTintOn(context, iconColor);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AppPressScale(
            child: AnimatedContainer(
              duration: motion.base,
              curve: AppEase.out,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              decoration: BoxDecoration(
                color: selected ? c.kit.hotTone.tint.withValues(alpha: .6) : c.cardBg,
                borderRadius: AppRadius.cardAll,
                border: Border.all(
                  color: selected ? c.kit.hotB : c.kit.line,
                  width: selected ? AppBorder.focus : AppBorder.hairline,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: AppIconSize.hero,
                    height: AppIconSize.xl,
                    decoration: BoxDecoration(color: well, borderRadius: AppRadius.controlAll),
                    child: Icon(icon, color: appInkOn(context, iconColor, well), size: AppIconSize.md),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpace.xs,
                          runSpacing: AppSpace.xxs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              title,
                              style: AppType.row(context).copyWith(
                                fontWeight: FontWeight.w600,
                                color: c.textDark,
                              ),
                            ),
                            if (badge != null) AppStatusBadge(label: badge!, tone: AppTone.brand, dense: true),
                          ],
                        ),
                        // the chosen one says what comes next; the others stay one line
                        if (selected || badge != null) Text(subtitle, style: AppType.meta(context)),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  _RadioDot(selected: selected),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
