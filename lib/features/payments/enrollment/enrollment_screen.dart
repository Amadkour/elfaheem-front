/// enrollment_screen.dart — single-course enrollment / payment.
///
/// Works on Flutter Mobile (full screen) and Web (centred, max 560 px).
/// STC Pay and bank transfer are gone; what's left is saved cards (Moyasar),
/// a new card, and free enrollment.
library;

import 'package:flutter_education_app/design/app_badges.dart' show AppStatusBadge, AppTone, appInkOn, appTintOn;
import 'package:flutter_education_app/design/app_blocks.dart';
import 'package:flutter_education_app/design/app_tabs.dart';
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppCard, AppListSkeleton, AppNeedsConnection;
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart' show offlineReadsOnline;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase, AppPressScale;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show coursePrimaryInk;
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
import 'package:flutter_education_app/core/app_digits.dart';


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
              EnrollStep.verifying => const PaymentVerifyingView(
                key: ValueKey('verifying'),
              ),
              EnrollStep.pending => PaymentResultView(
                key: const ValueKey('pending'),
                kind: ResultKind.pending,
                hero: hero('sc_enroll_k_pending'.tr),
                title: enroll.pendingIsManualReview
                    ? ResultCopy.pendingReviewTitle
                    : ResultCopy.pendingTitle,
                message: enroll.pendingIsManualReview
                    ? ResultCopy.pendingReviewMessage
                    : ResultCopy.pendingMessage,
                steps: enroll.pendingIsManualReview ? const ReceiptReviewSteps() : null,
                primaryLabel: 'back_to_home'.tr,
                onPrimary: () => popToHome(context),
                // Manual-transfer review only: let the student withdraw the
                // pending proof and go send a corrected one right away, instead
                // of waiting for the teacher to reject it first.
                secondaryLabel: enroll.pendingIsManualReview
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

    final label = enroll.isFree
        ? 'enroll_free_now'.tr
        : quote == null
        ? 'continue'.tr
        : '${'pay_action'.tr} ${quote.fmt(quote.total)} ${enroll.currencySymbol}';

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
                subtitle: enroll.course.teacher == null ? null : 'sd13_enroll_with'.tr.replaceAll('{teacher}', enroll.course.teacher!.name),
                icon: Icons.menu_book_outlined,
              ),
                children: [
                  if (!enroll.optionsLoaded)
                    const Padding(
                      padding: EdgeInsets.only(top: AppSpace.lg),
                      child: AppListSkeleton(items: 3, padding: EdgeInsets.zero),
                    )
                  else if (enroll.isFree)
                    const _FreeCourseBanner()
                  else
                    const _CheckoutCard(),
                ],
            ),
          ),
          EnrollConfirmBar(
            label: label,
            loading: enroll.isLoading,
            onTap: enroll.canConfirm ? () => enroll.confirm(context) : null,
          ),
        ],
      ),
    );
  }
}

// ── Shared helpers ────────────────────────────────────────────────────────────

String _fmtMoney(double v, String symbol) =>
    appDigits('${v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 2)} $symbol'); // platform_settings.digits

/// A free course: an emerald block (nothing to pay — it is already "yours"), the gift on a paper plate.
class _FreeCourseBanner extends StatelessWidget {
  const _FreeCourseBanner();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.lg),
      child: AppBlock(
        tone: AppBlockTone.emerald,
        child: Builder(builder: (context) {
          final b = AppBlock.colorsOf(context);
          return Row(
            children: [
              Container(
                width: AppTouch.primary,
                height: AppTouch.primary,
                decoration: BoxDecoration(color: c.cardBg, borderRadius: AppRadius.cardAll),
                child: Icon(Icons.card_giftcard_rounded, color: b.accentInk(c.success), size: AppIconSize.lg),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('free_course_banner_title'.tr, style: AppType.section(context).copyWith(color: b.ink)),
                    const SizedBox(height: AppSpace.xxs),
                    Text('free_banner_subtitle'.tr, style: AppType.body(context).copyWith(color: b.muted)),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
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
        border: Border.all(color: selected ? c.primary : c.divider, width: AppBorder.focus),
      ),
      child: selected ? Container(width: AppSpace.sm, height: AppSpace.sm, decoration: BoxDecoration(shape: BoxShape.circle, color: c.primary)) : null,
    );
  }
}

// ── The review card ───────────────────────────────────────────────────────────


/// Stu2Money `screen=enroll`: "راجع اشتراكك" — the plan pill, the rows of what is bought, the amount with its
/// "التفاصيل" chip, then the payment card (wide: beside it) and the coupon.
class _CheckoutCard extends StatelessWidget {
  const _CheckoutCard();

  @override
  Widget build(BuildContext context) {
    final enroll = context.watch<EnrollmentProvider>();
    final review = _ReviewCard(enroll: enroll);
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
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= AppWidth.reading.max;
        final left = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          review,
          if (coupon != null) ...[const SizedBox(height: AppSpace.md), coupon],
        ]);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('sd13_review_title'.tr, style: AppType.pageTitle(context)),
          const SizedBox(height: AppSpace.md),
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: left),
              const SizedBox(width: AppSpace.md),
              const SizedBox(width: AppWidth.control, child: pay),
            ])
          else ...[
            left,
            const SizedBox(height: AppSpace.md),
            pay,
          ],
        ]);
      }),
    );
  }
}

class _ReviewCard extends StatefulWidget {
  final EnrollmentProvider enroll;

  const _ReviewCard({required this.enroll});

  @override
  State<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<_ReviewCard> {
  /// null = the default: open when the quote carries VAT (the tax line is always on show), closed otherwise.
  bool? _openDetails;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final enroll = widget.enroll;
    final details = _openDetails ?? (enroll.quote?.showVat ?? false);
    final options = enroll.priceOptions;
    final course = enroll.course;
    final sel = enroll.selectedOption;
    final index = options.indexWhere((o) => o.plan == enroll.selectedPlan);
    Widget row(String label, String value) => Container(
          constraints: const BoxConstraints(minHeight: AppTouch.primary),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: kit.line, width: AppBorder.hairline))),
          child: Row(children: [
            Flexible(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(value, textAlign: TextAlign.end, style: AppType.bodyStrong(context))),
          ]),
        );
    final total = enroll.quote?.total ?? sel?.finalPrice;
    final shape = BorderRadius.circular(AppRadius.tile);
    final box = Container(
      key: const ValueKey('enroll.review'),
      decoration: BoxDecoration(color: c.cardBg, borderRadius: shape, border: Border.all(color: kit.line, width: AppBorder.strong)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (options.length > 1)
          Padding(
            padding: const EdgeInsets.all(AppSpace.xs),
            child: AppTabs(
              expand: true,
              index: index < 0 ? 0 : index,
              onChanged: (i) => enroll.selectPlan(options[i].plan),
              items: [for (final o in options) AppTabItem(PlanKeys.titleKey(o.plan).tr)],
            ),
          ),
        if (course.teacher != null) row('teacher'.tr, course.teacher!.name),
        row('sd13_kv_type'.tr, course.type == 'live' ? 'sd13_type_live'.tr : 'sd13_type_recorded'.tr),
        if (sel != null) row('sd13_kv_access'.tr, PlanKeys.accessKey(sel.plan).tr),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: kit.line, width: AppBorder.hairline))),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('sd13_kv_amount'.tr, style: AppType.meta(context)),
                Text('sd13_vat_included'.tr, style: AppType.meta(context)),
              ]),
            ),
            Flexible(
              flex: 2,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                if (total != null)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(_fmtMoney(total, enroll.currencySymbol), style: AppType.figure(context).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                  ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AppButton.ghost(
                  key: const ValueKey('enroll.details'),
                  label: 'sd13_details'.tr,
                  icon: details ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: AppButtonSize.sm,
                  onPressed: () => setState(() => _openDetails = !details),
                ),
                ),
              ]),
              ),
            ),
          ]),
        ),
      ]),
    );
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
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Text('payment_method'.tr, style: AppType.section(context)),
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
              customBadge: const _SecureBadge(),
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
              customBadge: const _SecureBadge(),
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

class _SecureBadge extends StatelessWidget {
  const _SecureBadge();

  @override
  Widget build(BuildContext context) =>
      AppStatusBadge(label: 'secure_badge'.tr, tone: AppTone.success, icon: Icons.lock_rounded, dense: true);
}

/// One way to pay: paper on a warm hairline, its mark in a tinted well; the chosen one carries the primary ring
/// and tint and a filled check at the end.
class _MethodTile extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final Color iconColor;
  final String title, subtitle;
  final String? badge;
  final Widget? customBadge;
  final VoidCallback onTap;

  const _MethodTile({
    required this.selected,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
    this.customBadge,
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
              padding: const EdgeInsets.all(AppSpace.sm),
              decoration: BoxDecoration(
                color: selected ? c.primaryTint : c.cardBg,
                borderRadius: AppRadius.cardAll,
                border: Border.all(
                  color: selected ? c.primaryFill : c.divider,
                  width: selected ? AppBorder.focus : AppBorder.hairline,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: AppTouch.min,
                    height: AppTouch.min,
                    decoration: BoxDecoration(color: well, borderRadius: AppRadius.controlAll),
                    child: Icon(icon, color: appInkOn(context, iconColor, well), size: AppIconSize.lg),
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
                                color: selected ? coursePrimaryInk(context) : c.textDark,
                              ),
                            ),
                            if (badge != null) AppStatusBadge(label: badge!, tone: AppTone.brand, dense: true),
                            ?customBadge,
                          ],
                        ),
                        const SizedBox(height: AppSpace.xxs / 2),
                        Text(subtitle, style: AppType.meta(context)),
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
