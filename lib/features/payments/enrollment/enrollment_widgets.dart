/// enrollment_widgets.dart — UI shared by the single-course and roadmap screens.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_area.dart' show AppArea;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppAreaScope, AppCard, AppCardVariant, AppHero, AppHeroOverlap, AppSuccess;
import 'package:flutter_education_app/design/app_motion_kit.dart' show BurstMoment;
import 'package:flutter_education_app/design/app_badges.dart' show appInkOn, appTintOn;
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/design/app_depth.dart' show AppExpandCard;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppCountUp, AppEase;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/config/app_config.dart' as helpers;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/app_loading_indicator.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/core/app_digits.dart';

bool isWideLayout(BuildContext context) =>
    MediaQuery.of(context).size.width > 600;

void popToHome(BuildContext context) {
  Navigator.of(context).pushReplacementNamed('/dashboard');
}
// ── Buttons ───────────────────────────────────────────────────────────────────

class SoftOutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const SoftOutlineButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  /// The kit's secondary button (paper, ink hairline) across the width.
  @override
  Widget build(BuildContext context) =>
      AppButton.secondary(label: label, onPressed: onTap, size: AppButtonSize.lg, expand: true);
}

/// Sticky bottom bar with the main action.
class EnrollConfirmBar extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onTap;

  const EnrollConfirmBar({
    super.key,
    required this.label,
    required this.loading,
    required this.onTap,
  });

  /// The kit's primary button at the phone hero size (56), across the width; busy keeps its width.
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.sm, AppSpace.xs, AppSpace.xs),
      child: AppButton.primary(label: label, onPressed: onTap, busy: loading, size: AppButtonSize.lg, expand: true),
    );
  }
}

// ── Fee breakdown ─────────────────────────────────────────────────────────────

class FeeBreakdownCard extends StatefulWidget {
  final FeeQuote? quote; // null while loading
  final String currencySymbol;

  const FeeBreakdownCard({
    super.key,
    required this.quote,
    required this.currencySymbol,
  });

  @override
  State<FeeBreakdownCard> createState() => _FeeBreakdownCardState();
}

class _FeeBreakdownCardState extends State<FeeBreakdownCard> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final q = widget.quote;
    final symbol = widget.currencySymbol;
    const tabular = [FontFeature.tabularFigures()];

    // the header: a quiet receipt mark, the editorial title, the total (it glides when the plan or method changes)
    Widget header({required bool loading}) => Row(
          children: [
            Container(
              width: AppIconSize.xl + AppSpace.xxs,
              height: AppIconSize.xl + AppSpace.xxs,
              decoration: BoxDecoration(color: c.primaryTint, borderRadius: AppRadius.chipAll),
              child: Icon(Icons.receipt_long_rounded, color: c.primary, size: AppIconSize.md),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text('billing_details'.tr, style: AppType.section(context))),
            if (loading)
              const SizedBox(height: AppIconSize.md, child: AppLoadingIndicator(showLogo: false))
            else
              Flexible(
                child: AppCountUp(
                  '${q!.fmt(q.total)} $symbol',
                  memoryKey: 'enroll.total.header',
                  style: AppType.bodyStrong(context).copyWith(color: c.textDark, fontFeatures: tabular),
                ),
              ),
          ],
        );

    if (q == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: AppRadius.cardAll,
          border: Border.all(color: c.divider, width: AppBorder.hairline),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: header(loading: true),
        ),
      );
    }

    // the kit's expanding card: a 48 px header button with its state, the body opening from where it is
    return AppExpandCard(
      expanded: _expanded,
      onExpandedChanged: (v) => setState(() => _expanded = v),
      header: header(loading: false),
      child: Builder(
        builder: (context) => Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.md),
                child: Column(
                  children: [
                    Divider(color: c.divider, height: AppBorder.hairline, thickness: AppBorder.hairline),
                    const SizedBox(height: AppSpace.md),
                    _FeeRow(
                      label: 'course_price'.tr,
                      value: q.fmt(q.coursePrice),
                      icon: Icons.school_rounded,
                    ),
                    if (q.couponDiscount > 0)
                      _FeeRow(
                        key: const ValueKey('enroll.coupon_discount'),
                        label: helpers.AppConfig.lang == 'ar' ? 'خصم القسيمة' : 'Coupon discount',
                        value: '−${q.fmt(q.couponDiscount)}',
                        icon: Icons.local_offer_rounded,
                        sub: q.couponCode,
                      ),
                    _FeeRow(
                      label: 'platform_fees'.tr,
                      value: q.fmt(q.platformFee),
                      icon: Icons.store_rounded,
                    ),
                    if (q.showVat)
                    _FeeRow(
                      label: 'VAT'.tr,
                      value: q.fmt(q.vatOnPlatform),
                      icon: Icons.receipt_rounded,
                    ),
                    _FeeRow(
                      label: 'gateway_fees'.tr,
                      value: q.fmt(q.gatewayFee),
                      icon: Icons.credit_card_rounded,
                      sub: q.gatewayLabel,
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Divider(color: c.divider, height: AppBorder.hairline, thickness: AppBorder.hairline),
                    const SizedBox(height: AppSpace.md),
                    // the total is the page's key figure: large, tabular, in ink (no gradient pill)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: Text('total_label'.tr, style: AppType.section(context))),
                        const SizedBox(width: AppSpace.sm),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerEnd,
                            child: AppCountUp(
                              '${q.fmt(q.total)} $symbol',
                              memoryKey: 'enroll.total',
                              style: AppType.figureLarge(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _FeeRow extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final String? sub;

  const _FeeRow({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.sub,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Row(
        children: [
          Icon(icon, size: AppIconSize.sm, color: c.textLight),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppType.body(context)),
                if (sub != null && sub!.isNotEmpty) Text(sub!, style: AppType.meta(context)),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(
            appDigits(value), // platform_settings.digits
            style: AppType.row(context).copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ))),
        ],
      ),
    );
  }
}

// ── Result screens ────────────────────────────────────────────────────────────

/// "نتأكد من الدفع" (Stu2Money `state=processing`): the area tint plate with a calm spinner, one line, nothing to
/// press.
class PaymentVerifyingView extends StatelessWidget {
  const PaymentVerifyingView({super.key});

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: AppCard(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: AppTouch.primary + AppSpace.xl,
              height: AppTouch.primary + AppSpace.xl,
              padding: const EdgeInsets.all(AppSpace.lg),
              decoration: BoxDecoration(color: set.tint, shape: BoxShape.circle),
              child: const AppLoadingIndicator(),
            ),
            const SizedBox(height: AppSpace.md),
            Text('verifying_payment_title'.tr, style: AppType.pageTitle(context), textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.xs),
            Text('verifying_payment_subtitle'.tr, style: AppType.body(context), textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }
}

enum ResultKind { success, pending, failed }

/// One widget for success / pending / failed (Stu2Money `state=ok / review / fail / rejected / refused`): success is
/// the kit's [AppSuccess] (the tick draws itself, M2, and the bounded burst, M11 — a booking confirmed); waiting and
/// failure are a card tinted in the warning / error tone with the mark, the title, one line, ONE filled button and
/// an optional ghost.
class PaymentResultView extends StatelessWidget {
  final ResultKind kind;
  final String title, message, primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const PaymentResultView({
    super.key,
    required this.kind,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.hero,
    this.steps,
  });

  /// Waiting on a receipt (Stu2Money state=review): what happens next as a short timeline under the message.
  final Widget? steps;

  /// The course's hero ("You enrolled in · Maths 2 · with Mr Majed", Stu2Money screen=enroll states): the result
  /// card rides up over its edge. Null: the card alone, centred.
  final Widget? hero;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final secondary = secondaryLabel == null
        ? null
        : AppButton.ghost(label: secondaryLabel!, onPressed: onSecondary, expand: true);
    final Widget body;
    if (kind == ResultKind.success) {
      final success = AppSuccess(
        title: title,
        message: message,
        actionLabel: primaryLabel,
        onAction: onPrimary,
        burst: BurstMoment.bookingConfirmed,
        secondary: secondary,
      );
      body = hero == null ? success : AppCard(child: success);
    } else if (hero != null) {
      // under the course hero: a white card with the toned mark (the tint stays on the mark, the card stays calm)
      final tone = kind == ResultKind.pending ? c.kit.warn : c.kit.error;
      final icon = kind == ResultKind.pending ? Icons.hourglass_top_rounded : Icons.error_outline_rounded;
      body = AppCard(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Semantics(
              liveRegion: true,
              child: Container(
                width: AppTouch.primary * 2,
                height: AppTouch.primary * 2,
                decoration: BoxDecoration(color: tone.tint, shape: BoxShape.circle),
                child: Icon(icon, color: tone.ink, size: AppIconSize.hero),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Text(title, textAlign: TextAlign.center, style: AppType.pageTitle(context)),
          const SizedBox(height: AppSpace.xs),
          Text(message, textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
          if (steps != null) ...[const SizedBox(height: AppSpace.md), steps!],
          const SizedBox(height: AppSpace.lg),
          AppButton.hot(label: primaryLabel, onPressed: onPrimary, expand: true),
          if (secondary != null) ...[const SizedBox(height: AppSpace.xs), secondary],
        ]),
      );
    } else {
      final tone = kind == ResultKind.pending ? c.kit.warn : c.kit.error;
      final icon = kind == ResultKind.pending ? Icons.hourglass_top_rounded : Icons.error_outline_rounded;
      body = AppCard(
        variant: AppCardVariant.tint,
        tone: tone,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Semantics(
              liveRegion: true,
              child: Container(
                width: AppTouch.primary + AppSpace.lg,
                height: AppTouch.primary + AppSpace.lg,
                decoration: BoxDecoration(color: tone.color, shape: BoxShape.circle),
                child: Icon(icon, color: c.onHero, size: AppIconSize.hero),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Text(title, textAlign: TextAlign.center, style: AppType.pageTitle(context).copyWith(color: tone.ink)),
          const SizedBox(height: AppSpace.xs),
          Text(message, textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
          const SizedBox(height: AppSpace.lg),
          AppButton.primary(label: primaryLabel, onPressed: onPrimary, expand: true),
          if (secondary != null) ...[const SizedBox(height: AppSpace.xs), secondary],
        ]),
      );
    }
    final h = hero;
    if (h != null) {
      return ListView(padding: const EdgeInsets.only(bottom: AppSpace.xl), children: [
        AppHeroOverlap(hero: h, body: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.md), child: body)),
      ]);
    }
    return Center(child: SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.md), child: body));
  }
}

/// A receipt under review (Stu2Money state=review): Sent → We check it → The course opens, the done step ticked,
/// the current one numbered in the warning tone, the next one plain, joined by a short rail.
class ReceiptReviewSteps extends StatelessWidget {
  const ReceiptReviewSteps({super.key, this.current = 1});

  /// 0 sent, 1 checking, 2 open.
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final warn = c.kit.warn;
    final steps = [
      ('sd2_review_s1'.tr, 'sd2_review_s1_d'.tr),
      ('sd2_review_s2'.tr, 'sd2_review_s2_d'.tr),
      ('sd2_review_s3'.tr, 'sd2_review_s3_d'.tr),
    ];
    final lastStep = steps.length - 1;
    return Container(
      padding: AppSpace.card,
      decoration: BoxDecoration(color: warn.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < steps.length; i++)
          Semantics(
            container: true,
            label: '${i + 1}. ${steps[i].$1}, ${steps[i].$2}',
            child: ExcludeSemantics(
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Column(children: [
                    Container(
                      width: AppIconSize.xl,
                      height: AppIconSize.xl,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < current ? c.kit.ok.color : (i == current ? warn.color : c.cardBg),
                      ),
                      child: i < current
                          ? Icon(Icons.check_rounded, size: AppIconSize.sm, color: c.onHero)
                          : Text(appDigits('${i + 1}'),
                              style: AppType.label(context).copyWith(
                                  color: i == current ? appInkOn(context, c.textDark, warn.color) : c.textDark, fontWeight: FontWeight.w700)),
                    ),
                    if (i < steps.length - 1)
                      Expanded(child: Container(width: AppBorder.strong, color: warn.color)),
                  ]),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: i < lastStep ? AppSpace.md : AppSpace.xxs),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(steps[i].$1, style: AppType.bodyStrong(context)),
                        Text(steps[i].$2, style: AppType.meta(context)),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// The course hero over an enrolment result (Stu2Money screen=enroll): [kicker] ("You enrolled in"), the course's
/// title and "with" its teacher.
Widget enrollResultHero({required String kicker, required String course, String? teacher}) => AppHero(
      kicker: kicker,
      title: course,
      subtitle: teacher == null || teacher.isEmpty ? null : 'sc_enroll_with'.tr.replaceAll('{name}', teacher),
      wipe: false,
    );

/// Copy for the three result kinds, shared so both flows say the same thing.
class ResultCopy {
  static String get pendingTitle => 'payment_pending_title'.tr;

  static String get pendingMessage => 'payment_pending_message'.tr;

  // Shown instead of the pair above when the student already has a manual
  // transfer (bank/InstaPay) proof awaiting teacher review for this course —
  // see EnrollmentProvider.pendingIsManualReview.
  static String get pendingReviewTitle => 'payment_pending_review_title'.tr;

  static String get pendingReviewMessage => 'payment_pending_review_message'.tr;

  static String get failedTitle => 'payment_failed_title'.tr;

  static String get failedFallback => 'payment_failed_fallback'.tr;

  // Shown instead of failedTitle when EnrollStep.failed was reached because
  // a teacher rejected a manual transfer — see
  // EnrollmentProvider.manualTransferRejected.
  static String get rejectedTitle => 'payment_rejected_title'.tr;
}

// ── Payment-status badge (course details, next to the enroll button) ───────────

/// Shows the status of a student's outstanding manual-transfer (bank/
/// InstaPay) request for a course, wherever it's dropped in — typically
/// right above the enroll button on the course details screen — so a
/// student with a pending or rejected request sees it before trying to
/// enroll again. Renders nothing when there's no manual-transfer history,
/// or the last one was cancelled/approved (approved implies they're already
/// enrolled, which the normal "isEnrolled" UI already covers).
///
/// Independent of EnrollmentProvider by design: it fetches
/// GET /api/v1/payments/transfer-status itself, so it can be dropped next to
/// the enroll button without that screen needing its own provider wired up
/// for it.
class ManualTransferStatusBanner extends StatefulWidget {
  final String courseId;

  /// Called when the student taps "send payment again" on a rejected
  /// request — normally: reopen the enrollment screen.
  final VoidCallback onRetry;

  const ManualTransferStatusBanner({
    super.key,
    required this.courseId,
    required this.onRetry,
  });

  @override
  State<ManualTransferStatusBanner> createState() =>
      _ManualTransferStatusBannerState();
}

class _ManualTransferStatusBannerState
    extends State<ManualTransferStatusBanner> {
  final _api = ApiClient();
  bool _loading = true;
  String? _status; // "pending" | "approved" | "rejected" | "cancelled" | null
  String? _rejectionReason;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ManualTransferStatusBanner old) {
    super.didUpdateWidget(old);
    if (old.courseId != widget.courseId) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    String? status;
    String? reason;
    try {
      final raw = await _api.get(
        '/api/v1/payments/transfer-status?course_id=${widget.courseId}',
      );
      final json = asJsonMap(raw);
      status = json?['status'] as String?;
      reason = json?['rejection_reason'] as String?;
    } catch (_) {
      // No connectivity / unauthenticated / etc. — badge just stays hidden.
      status = null;
    }
    if (!mounted) return;
    setState(() {
      _status = status;
      _rejectionReason = reason;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading ||
        _status == null ||
        _status == 'cancelled' ||
        _status == 'approved') {
      return const SizedBox.shrink();
    }
    final c = context.colors;
    final isRejected = _status == 'rejected';
    final tone = isRejected ? c.danger : context.colors.warning;
    // an opaque tint of the tone with its ink at AA (warning text on its tint needs the darker ink)
    final tint = appTintOn(context, tone);
    final ink = appInkOn(context, tone, tint);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.sm, AppSpace.sm, AppSpace.xs),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: Color.lerp(tint, tone, 0.35)!, width: AppBorder.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs / 2),
            child: Icon(
              isRejected ? Icons.error_outline_rounded : Icons.hourglass_top_rounded,
              color: ink,
              size: AppIconSize.md,
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isRejected ? 'transfer_rejected_banner_title'.tr : 'transfer_pending_banner_title'.tr,
                  style: AppType.bodyStrong(context).copyWith(color: ink),
                ),
                if (isRejected && (_rejectionReason?.isNotEmpty ?? false)) ...[
                  const SizedBox(height: AppSpace.xxs),
                  Text(_rejectionReason!, style: AppType.meta(context).copyWith(color: c.textDark)),
                ],
                const SizedBox(height: AppSpace.xxs),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton.ghost(
                    label: isRejected ? 'resend_transfer_request'.tr : 'view_request_details'.tr,
                    size: AppButtonSize.sm,
                    onPressed: widget.onRetry,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Thin scaffold used by both screens so direction + background match.
class EnrollScaffold extends StatelessWidget {
  final Widget child;

  const EnrollScaffold({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // the money area of the redesign (S-D): the kit's buttons, states and success marks take its accent
    return SdArea(area: AppArea.money, child: SafeArea(
      child: BasePage(
        useWebCard: true,
        width: AppWidth.reading,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xs),
          // a step swap is a crossfade with a short glide (one object changing, not two queued animations)
          child: AnimatedSwitcher(
            duration: AppMotion.of(context).slow,
            switchInCurve: AppEase.out,
            switchOutCurve: AppEase.out,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween(begin: const Offset(.03, 0), end: Offset.zero).animate(anim),
                child: child,
              ),
            ),
            child: child,
          ),
        ),
      ),
    ));
  }
}

/// Re-export so screens can build a ScreenAppBar without another import.
Widget enrollAppBar(String title) => ScreenAppBar(title: title);
