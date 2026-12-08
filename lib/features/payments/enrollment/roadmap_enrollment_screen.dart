/// roadmap_enrollment_screen.dart — enrol in a whole roadmap and pay for every
/// course on it in ONE checkout.
///
/// Open it from the course profile's roadmap card:
///   Navigator.of(context).push(MaterialPageRoute(
///     builder: (_) => RoadmapEnrollmentScreen(courseId: course.id, courseName: course.name)));
library;

import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuRules;
import 'package:flutter_education_app/features/profile/sd_area.dart' show SdHeroList;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';
import 'package:flutter_education_app/features/org/org_levels_pages.dart' show showEnrollBlock;
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_widgets.dart';
import 'package:flutter_education_app/features/payments/enrollment/payment_flow_provider.dart' show EnrollStep, SeatRefusal;
import 'package:flutter_education_app/features/payments/enrollment/roadmap_enrollment_provider.dart';

class RoadmapEnrollmentScreen extends StatelessWidget {
  final int courseId;
  final String? courseName;
  const RoadmapEnrollmentScreen({super.key, required this.courseId, this.courseName});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => RoadmapEnrollmentProvider(courseId)..scheduleLoad(),
      child: _RoadmapView(courseName: courseName),
    );
  }
}

class _RoadmapView extends StatelessWidget {
  final String? courseName;
  const _RoadmapView({required this.courseName});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<RoadmapEnrollmentProvider>();
    final count = p.quote?.activatedCount ?? 0;
    final title = (courseName ?? '').isEmpty ? 'sd_path_title'.tr : courseName!;
    Widget hero(String kicker) => enrollResultHero(kicker: kicker, course: title);
    final full = p.seatRefusal == SeatRefusal.full; // nothing was charged, and trying again cannot help

    return EnrollScaffold(
      child: switch (p.step) {
        EnrollStep.method => _RoadmapBody(key: const ValueKey('body'), courseName: courseName),
        EnrollStep.verifying => PaymentVerifyingView(key: const ValueKey('verifying'), hero: hero('sd2_path_kicker'.tr)),
        EnrollStep.pending => PaymentResultView(
          key: const ValueKey('pending'),
          kind: ResultKind.pending,
          hero: hero('sc_enroll_k_pending'.tr),
          title: (p.seatRefusal == SeatRefusal.paidInReview ? 'u6_paid_full_title' : 'payment_pending_title').tr,
          message: (p.seatRefusal == SeatRefusal.paidInReview ? 'u6_paid_full_body' : 'roadmap_pending_message').tr,
          primaryLabel: 'back_to_home'.tr,
          onPrimary: () => popToHome(context),
        ),
        EnrollStep.success => PaymentResultView(
          key: const ValueKey('success'),
          kind: ResultKind.success,
          hero: hero('sc_enroll_k_ok'.tr),
          title: 'roadmap_success_title'.tr,
          message: count > 1
              ? '${appNumber(count)} ${'roadmap_courses_activated_suffix'.tr}'
              : 'enroll_success_message'.tr,
          next: p.quote == null ? null : RoadmapOpened(items: p.quote!.items),
          primaryLabel: 'start_learning_now'.tr,
          onPrimary: () => popToHome(context),
        ),
        EnrollStep.failed => PaymentResultView(
          key: const ValueKey('failed'),
          kind: ResultKind.failed,
          hero: hero('sc_enroll_k_pending'.tr),
          title: (full ? 'u6_course_full_title' : 'payment_failed_title').tr,
          icon: full ? Icons.group_outlined : null,
          message: p.failureReason ?? 'payment_failed_fallback'.tr,
          primaryLabel: (full ? 'enroll_refused_back' : 'try_again_payment').tr,
          onPrimary: full ? () => Navigator.of(context).maybePop() : p.backToMethod,
          secondaryLabel: 'back_to_home'.tr,
          onSecondary: () => popToHome(context),
        ),
      },
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════

class _RoadmapBody extends StatelessWidget {
  final String? courseName;
  const _RoadmapBody({super.key, required this.courseName});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<RoadmapEnrollmentProvider>();
    final quote = p.quote;
    final c = context.colors;
    // Paid courses in the bundle + card payments closed by the admin → can't check out.
    final blocked = quote != null && quote.payableCount > 0 && !p.cardAvailable;

    // organization prerequisites (403 roadmap_prerequisites): explain once in the enrolment-blocked sheet
    final prereq = p.block;
    if (prereq != null && p.takeBlockToShow()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) showEnrollBlock(context, prereq);
      });
    }

    Widget content;
    if (prereq != null) {
      content = _PrereqBlocked(reason: prereq);
    } else if (p.loadFailed) {
      content = Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('roadmap_load_failed'.tr, style: c.h3),
          const SizedBox(height: 16),
          SizedBox(width: 200, child: SoftOutlineButton(label: 'retry'.tr, onTap: p.load)),
        ]),
      );
    } else if (quote == null) {
      content = const AppListSkeleton(items: 4);
    } else {
      content = RoadmapQuoteView(
        courseName: courseName,
        quote: quote,
        currencySymbol: p.currencySymbol,
        blocked: blocked,
        action: EnrollInlineAction(
          label: _label(quote, p.currencySymbol),
          loading: p.isLoading,
          onTap: (quote.nothingToDo || blocked) ? null : () => p.confirm(context),
        ),
      );
    }

    return Center(
      child: Column(children: [
        enrollAppBar('roadmap_enrollment_title'.tr),
        // redesign S-D (Stu2Money `screen=path`): the path's name on the money hero, the courses in one card under it
        Expanded(child: content),
        if (quote != null)
          EnrollConfirmBar(
            label: quote.fees == null ? _label(quote, p.currencySymbol) : 'c1_en_confirm_pay'.tr,
            amountLabel: 'sd13_kv_amount'.tr,
            amount: quote.fees == null ? null : enrollMoney(quote.fees!.total, p.currencySymbol),
            loading: p.isLoading,
            onTap: (quote.nothingToDo || blocked || prereq != null) ? null : () => p.confirm(context),
          ),
      ]),
    );
  }

  String _label(RoadmapQuote q, String symbol) {
    if (q.nothingToDo) return 'roadmap_all_enrolled'.tr;
    final fees = q.fees;
    if (fees == null) return '${'roadmap_enroll_free_prefix'.tr} ${appNumber(q.freeCount)} ${'roadmap_course_unit'.tr}';
    return '${'c1_en_confirm_pay'.tr} ${enrollMoney(fees.total, symbol)}';
  }
}

class _PrereqBlocked extends StatelessWidget {
  final Map<String, dynamic> reason;
  const _PrereqBlocked({required this.reason});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final blocked = (reason['blocked'] as List?)?.length ?? 0;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(color: c.warning.withValues(alpha: .12), shape: BoxShape.circle),
            child: Icon(Icons.lock_clock_rounded, color: c.warning, size: 36),
          ),
          const SizedBox(height: 14),
          Text('roadmap_prereq_title'.tr, style: c.h3, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            blocked > 0 ? '${'roadmap_prereq_body'.tr} ($blocked)' : 'roadmap_prereq_body'.tr,
            style: c.caption.copyWith(height: 1.6),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: 220,
            child: SoftOutlineButton(label: 'roadmap_prereq_see_why'.tr, onTap: () => showEnrollBlock(context, reason)),
          ),
        ]),
      ),
    );
  }
}

class _CardUnavailableBanner extends StatelessWidget {
  const _CardUnavailableBanner();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.danger.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.danger.withValues(alpha: .25)),
      ),
      child: Row(children: [
        Icon(Icons.info_outline_rounded, color: c.danger, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text('roadmap_card_unavailable'.tr, style: c.caption.copyWith(height: 1.5))),
      ]),
    );
  }
}

class _Intro extends StatelessWidget {
  final String? courseName;
  final RoadmapQuote quote;
  const _Intro({required this.courseName, required this.quote});

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (quote.payableCount > 0) '${appNumber(quote.payableCount)} ${'roadmap_paid'.tr}',
      if (quote.freeCount > 0) '${appNumber(quote.freeCount)} ${'roadmap_free'.tr}',
      if (quote.ownedCount > 0) '${appNumber(quote.ownedCount)} ${'roadmap_already_enrolled'.tr}',
    ];
    return Text('${appNumber(quote.items.length)} ${'roadmap_courses_word'.tr}${AppConfig.lang == 'ar' ? '، ' : ', '}${parts.join(AppConfig.lang == 'ar' ? '، ' : ', ')}', style: AppType.meta(context));
  }
}

/// The path's checkout over plain values (Stu2Money screen=path): the hero ("Enrolling in", the path's name, "every
/// course of the path in one enrolment"), then one card: "Review the path", the counts, a course per row (owned ones
/// tinted with their pill, paid ones with their price, free ones with their pill) and the fees.
class RoadmapQuoteView extends StatelessWidget {
  const RoadmapQuoteView({super.key, required this.quote, required this.currencySymbol, this.courseName, this.blocked = false, this.action});

  /// The wide layout's button inside the card.
  final Widget? action;

  final RoadmapQuote quote;
  final String currencySymbol;
  final String? courseName;

  /// Paid courses with card payments closed: the banner says so.
  final bool blocked;

  @override
  Widget build(BuildContext context) {
    final title = (courseName ?? '').isEmpty ? 'sd_path_title'.tr : courseName!;
    final list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final it in quote.items)
        ParentComponent(
          featureKey: 'roadmap_enroll.items',
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: _RoadmapItemTile(item: it, currencySymbol: currencySymbol),
          ),
        ),
    ]);
    final card = AppCard(
      padding: AppSpace.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('sd2_path_review'.tr, style: AppType.pageTitle(context)),
        const SizedBox(height: AppSpace.xs),
        ParentComponent(featureKey: 'roadmap_enroll.intro', child: _Intro(courseName: courseName, quote: quote)),
        if (blocked) ...[
          const SizedBox(height: AppSpace.sm),
          const _CardUnavailableBanner(),
        ],
        const SizedBox(height: AppSpace.md),
        if (quote.fees == null) list else EnrollColumns(main: list, side: _PathFees(quote: quote, currencySymbol: currencySymbol)),
        ?action,
      ]),
    );
    return SdHeroList(
      width: AppWidth.wide,
      hero: AppHero(leading: EnrollBook(name: title), kicker: 'sd2_path_kicker'.tr, title: title, subtitle: 'sd_path_sub'.tr, wipe: false),
      children: [card],
    );
  }
}

/// The path's bill in the review's frame: the new courses, the fees that are there, the total in the large face.
class _PathFees extends StatelessWidget {
  const _PathFees({required this.quote, required this.currencySymbol});

  final RoadmapQuote quote;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final f = quote.fees!;
    String m(double v) => enrollMoney(v, currencySymbol);
    return ParentComponent(
      featureKey: 'roadmap_enroll.fees',
      child: EnrollFacts(children: [
        EnrollFactRow(
          first: true,
          label: countText(quote.payableCount,
              ar1: 'دورة جديدة', ar2: 'دورتان جديدتان', arFew: '{n} دورات جديدة', arMany: '{n} دورة جديدة', en1: '1 new course', en: '{n} new courses'),
          value: m(f.coursePrice + (quote.discountAmount ?? 0)),
        ),
        if ((quote.discountAmount ?? 0) > 0)
          EnrollFactRow(
            label: quote.discountPercent == null ? 'c1_en_discount'.tr : 'w3_discount_n'.tr.replaceAll('{p}', appPercent(quote.discountPercent!)),
            value: '−${m(quote.discountAmount!)}',
            ink: context.colors.kit.ok.ink,
          ),
        if (f.couponDiscount > 0) EnrollFactRow(label: 'c1_en_discount'.tr, value: '−${m(f.couponDiscount)}', ink: context.colors.kit.ok.ink),
        if (f.platformFee > 0) EnrollFactRow(label: 'platform_fees'.tr, value: m(f.platformFee)),
        if (f.showVat) EnrollFactRow(label: 'VAT'.tr, value: m(f.vatOnPlatform)),
        if (f.gatewayFee > 0) EnrollFactRow(label: 'gateway_fees'.tr, value: m(f.gatewayFee)),
        EnrollTotalRow(label: 'total_label'.tr, note: 'sd13_vat_included'.tr, value: m(f.total)),
      ]),
    );
  }
}

/// After the path's payment: every course it opened, with "Yours now".
class RoadmapOpened extends StatelessWidget {
  const RoadmapOpened({super.key, required this.items});

  final List<RoadmapItem> items;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final it in items)
          if (it.state != RoadmapItemState.owned)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: _RoadmapItemTile(item: it, currencySymbol: '', opened: true),
            ),
        StuRules(items: [
          (icon: Icons.menu_book_outlined, text: 'c1_en_in_courses_n'.tr),
          (icon: Icons.calendar_month_outlined, text: 'c1_en_in_schedule'.tr),
        ]),
      ]);
}

class _RoadmapItemTile extends StatelessWidget {
  final RoadmapItem item;
  final String currencySymbol;
  const _RoadmapItemTile({required this.item, required this.currencySymbol, this.opened = false});

  /// Just paid for: "Yours now" instead of the price.
  final bool opened;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final owned = item.state == RoadmapItemState.owned;
    final pill = opened ? 'c1_en_yours'.tr : switch (item.state) {
      RoadmapItemState.owned => 'enrolled'.tr,
      RoadmapItemState.free => 'free'.tr,
      RoadmapItemState.payable => null,
    };
    final price = enrollMoney(item.price, currencySymbol);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: owned ? k.ok.tint : c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(
          color: item.isCurrent && !opened ? c.primary : (owned ? k.ok.tint : k.line),
          width: item.isCurrent ? AppBorder.strong : AppBorder.hairline,
        ),
      ),
      child: Row(children: [
        if (item.imageUrl.trim().isEmpty)
          AppIconBox(
            icon: item.state == RoadmapItemState.free ? Icons.task_alt_rounded : Icons.school_rounded,
            tone: k.accent(AppAccent.values[item.courseId.abs() % AppAccent.values.length]),
            size: AppTouch.primary,
            solid: true,
          )
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.glyph),
            child: AppNetworkImage(
              url: item.imageUrl,
              width: AppTouch.primary,
              height: AppTouch.primary,
              heroTag: 'roadmap-enroll-${item.courseId}',
            ),
          ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          flex: 2,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (item.isCurrent && !opened)
              Text('roadmap_current_course'.tr,
                  style: AppType.meta(context).copyWith(color: c.primary, fontWeight: FontWeight.w700)),
            Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            if (item.teacherName != null)
              Text(item.teacherName!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            if (owned) Text('sd2_path_owned_line'.tr, style: AppType.meta(context)),
          ]),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: pill != null
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
                  decoration: BoxDecoration(color: owned ? c.cardBg : k.ok.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Text(pill,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.meta(context).copyWith(color: k.ok.ink, fontWeight: FontWeight.w700)),
                )
              : FittedBox(fit: BoxFit.scaleDown, child: Text(price, style: AppType.bodyStrong(context)))),
        ),
      ]),
    );
  }
}
