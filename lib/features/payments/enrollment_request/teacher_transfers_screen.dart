/// teacher_transfers_screen.dart — teacher's "Payment requests" screen:
/// review bank-transfer / InstaPay proofs and accept or reject them, either
/// with the buttons or by dragging the card (accept one way, reject the other).
///
/// An admin or a super admin signed in gets the admins' one-at-a-time review of the same queue
/// (AdminTransferReview, redesign A1 rows 033-034); a teacher keeps this list.
///
/// Open from the teacher dashboard:
///   Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TeacherTransfersScreen()));
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_chip.dart' show EntityGuardedChip;
import 'package:flutter_education_app/utils/widget/swipe_request_card.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/utils/helpers.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_contrast.dart' show ensureContrast;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/utils/widget/app_loading_indicator.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2HeroPage;
import 'package:flutter_education_app/features/profile/teacher/t2b_parts.dart' show T2bHeroFigures;
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuDashLine;
import 'package:flutter_education_app/features/sessions/teacher/students/course_students_logic.dart' show agoText;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale, AppReveal;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/admin/approvals/admin_transfer_review.dart' show AdminTransferReview;
import 'package:flutter_education_app/features/admin/sup/sup_parts_fin.dart' show finMoney;
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/courses/seats/seat_inbox.dart';
import 'package:flutter_education_app/features/profile/student_open.dart' show StudentTap;
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';

class TeacherTransfersScreen extends StatefulWidget {
  const TeacherTransfersScreen({super.key});

  @override
  State<TeacherTransfersScreen> createState() => _TeacherTransfersScreenState();
}

class _TeacherTransfersScreenState extends State<TeacherTransfersScreen> {
  @override
  void initState() {
    super.initState();
    // X11: a teacher no longer collects transfers (the server answers 403), so nothing loads here: the page is the
    // seat requests alone.
  }

  /// An admin or a super admin is signed in (no auth provider above: a teacher's view).
  bool _staff(BuildContext context) {
    String? role;
    try {
      role = Provider.of<MyAuthProvider>(context, listen: false).currentUser?.role;
    } catch (_) {}
    return const {'admin', 'super-admin', 'developer'}.contains(role?.trim().toLowerCase());
  }

  @override
  Widget build(BuildContext context) => _staff(context) ? const AdminTransferReview() : const _TransfersView();
  // (features/profile/student_open.dart, X1) once that helper is merged; it is not on this branch yet.
}

/// How long a review takes: minutes, then hours, then days.
String reviewTimeText(int minutes) {
  if (minutes >= 48 * 60) {
    return countText((minutes / 1440).round(), ar1: 'يوم', ar2: 'يومان', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days');
  }
  if (minutes >= 60) {
    return countText((minutes / 60).round(), ar1: 'ساعة', ar2: 'ساعتان', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 hour', en: '{n} hours');
  }
  return countText(minutes < 1 ? 1 : minutes,
      ar1: 'دقيقة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes');
}

class _TransfersView extends StatefulWidget {
  /// X11: [showTransfers] stays false for every teacher (the transfers tab and its requests are the admin's page,
  /// `AdminTransferReview`); the tab code below is kept for a later role that may collect transfers.
  // ignore: unused_element_parameter
  const _TransfersView({this.showTransfers = false});

  final bool showTransfers;

  @override
  State<_TransfersView> createState() => _TransfersViewState();
}

class _TransfersViewState extends State<_TransfersView> {
  /// The seat requests (remote / in person, server 0227), the page's second part; null while the kill switch
  /// `courses.seat_requests` is off, and then the page is the transfers alone, as before.
  SeatInboxController? _seats;
  int _tab = 0;

  /// The teacher chose a part; until then the page opens on the one that has something waiting.
  bool _picked = false;

  @override
  void initState() {
    super.initState();
    if (!seatRequestsOff()) {
      _seats = SeatInboxController()
        ..addListener(_onSeats)
        ..load();
    }
  }

  void _onSeats() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _seats?.removeListener(_onSeats);
    _seats?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<TeacherTransfersProvider>();
    final c = context.colors;
    final seats = _seats;
    final showTransfers = widget.showTransfers;
    final tab = !showTransfers ? 1 : (seats == null ? 0 : (_picked ? _tab : (seats.pending > 0 && p.hasLoaded && p.items.isEmpty ? 1 : 0)));

    // Not loaded yet: loader, or error + retry if the first load failed.
    final failedFirstLoad =
        !p.hasLoaded && !p.isLoading && p.errorMessage != null;
    final currencies = {for (final x in p.items) x.currency};
    final total = p.items.fold<double>(0, (a, x) => a + x.amount);

    return Directionality(
      textDirection: Helpers.pageDirection,
      // T1 (Tea1Home?screen=transfers): the teacher hero with the two counts, the requests ride up over it
      child: T2HeroPage(
        pageKey: const ValueKey('transfer_requests'),
        title: !showTransfers ? 'sr_seat_requests'.tr : seats == null ? 'transfer_requests_title'.tr : 'enrollment_requests'.tr,
        onRefresh: tab == 1 && seats != null ? seats.load : p.load,
        hero: AppHero(
          title: !showTransfers ? 'sr_seat_requests'.tr : seats == null ? 'transfer_requests_title'.tr : 'enrollment_requests'.tr,
          subtitle: tab == 1 ? 'seat_inbox_sub'.tr : 't1_hm_transfers_sub'.tr,
          // one row of small tiles on a phone
          bottom: tab == 1
              ? (seats == null || seats.data == null
                  ? null
                  : T2bHeroFigures(stats: [AppHeroStat(value: appDigits('${seats.pending}'), label: 't1_hm_tr_waiting'.tr)]))
              : !p.hasLoaded ? null : T2bHeroFigures(stats: [
            AppHeroStat(value: appDigits('${p.items.length}'), label: 't1_hm_tr_waiting'.tr),
            if (p.items.isNotEmpty && currencies.length == 1)
              AppHeroStat(value: finMoney(total, currencies.first), label: 't1_hm_tr_total'.tr),
            if (p.avgReviewMinutes case final int m) AppHeroStat(value: reviewTimeText(m), label: 'w3_tr_avg'.tr),
          ]),
        ),
        children: [
          if (showTransfers && seats != null) ...[
            AppTabs(
              key: const ValueKey('transfer_requests.parts'),
              expand: true,
              index: tab,
              onChanged: (i) => setState(() {
                _picked = true;
                _tab = i;
              }),
              items: [
                AppTabItem('seat_tab_transfers'.tr, count: p.items.isEmpty ? null : p.items.length),
                AppTabItem('seat_tab_seats'.tr, count: seats.pending == 0 ? null : seats.pending),
              ],
            ),
            const SizedBox(height: AppSpace.md),
          ],
          if (tab == 1 && seats == null)
            RequestStateView(icon: Icons.task_alt_rounded, message: 'no_pending_requests'.tr)
          else if (tab == 1)
            SeatInboxSection(controller: seats!)
          else if (!p.hasLoaded && !failedFirstLoad)
            const AppListSkeleton(padding: EdgeInsets.zero)
          else if (failedFirstLoad)
            RequestStateView(
              icon: Icons.error_outline_rounded,
              color: c.danger,
              message: p.errorMessage ?? 'failed_to_load'.tr,
              actionLabel: 'retry'.tr,
              onAction: p.load,
            )
          else if (p.items.isEmpty)
            RequestStateView(icon: Icons.task_alt_rounded, message: 'no_pending_requests'.tr)
          else ...[
            for (var i = 0; i < p.items.length; i++)
              // The screen's one entrance: the first requests settle in once per visit.
              AppReveal(
                key: ValueKey(p.items[i].paymentId),
                index: i,
                group: 'transfers',
                child: _TransferCard(transfer: p.items[i]),
              ),
            // dragging is a phone's way to answer: a wide window has the buttons in view
            if (MediaQuery.sizeOf(context).width < Breakpoints.mobile)
              SwipeHintBanner(key: const ValueKey('transfer_requests.hint'), count: p.items.length),
          ],
        ],
      ),
    );
  }
}

class _TransferCard extends StatelessWidget {
  final PendingTransfer transfer;

  const _TransferCard({required this.transfer});

  static List<String> get _quickReasons => [
    'transfer_reason_unclear_receipt'.tr,
    'transfer_reason_amount_mismatch'.tr,
    'transfer_reason_invalid_details'.tr,
  ];

  Future<bool> _approve(BuildContext context) async {
    final p = context.read<TeacherTransfersProvider>();

    final ok = await p.approve(transfer.paymentId);
    showRequestSnack(
      ok
          ? 'request_approved'.tr
          : (p.errorMessage ?? 'request_approve_failed'.tr),
      error: !ok,
      icon: ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
    );
    return ok;
  }

  Future<bool> _reject(BuildContext context) async {
    final p = context.read<TeacherTransfersProvider>();

    final reason = await showAppSheet<String>(
      context,
      (_) => TransferRejectBody(
        studentName: transfer.studentName,
        title: 'rejection_reason_title'.tr,
        hint: 'rejection_reason_hint'.tr,
        quickReasons: _quickReasons,
      ),
    );
    if (reason == null || reason.isEmpty) {
      return false; // cancelled → spring back
    }

    final ok = await p.reject(transfer.paymentId, reason);
    showRequestSnack(
      ok
          ? 'request_rejected'.tr
          : (p.errorMessage ?? 'request_reject_failed'.tr),
      error: true, // a rejection reads as red, as before
      icon: ok ? Icons.cancel_rounded : Icons.error_outline_rounded,
    );
    return ok;
  }

  void _openImage(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: context.colors.heroShade,
        insetPadding: const EdgeInsets.all(AppSpace.sm),
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.sheet))),
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Image.network(
                  transfer.proofImageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: context.colors.onHeroMuted,
                      size: AppIconSize.hero,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: AppSpace.xs,
              right: AppSpace.xs,
              child: IconButton(tooltip: t('إغلاق', 'Close'), 
                onPressed: () => Navigator.pop(ctx),
                icon: Icon(Icons.close_rounded, color: context.colors.onHero),
                style: IconButton.styleFrom(backgroundColor: context.colors.heroGlass),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    final x = transfer;
    final kit = c.kit;
    final method = x.isBankTransfer ? 'transfer_bank_title'.tr : 'transfer_instapay_title'.tr;
    final fees = x.fees == null ? null : x.fees!.platformFee + x.fees!.vatOnPlatform + x.fees!.gatewayFee;

    final badge = AppStatusBadge(label: method, tone: x.isBankTransfer ? AppTone.info : AppTone.brand);
    Widget whoRow(bool narrow) => Row(children: [
      StudentTap(id: x.studentId, name: x.studentName, child: RequestAvatar(name: x.studentName)),
      AppSpace.gapSm,
      Expanded(
        // D-290: a teacher and an admin both read this queue, so the server says per mention whether the record opens
        // (POST /entities/access, one request for the whole list)
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          StudentTap(id: x.studentId, name: x.studentName, child: Text(x.studentName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(fontWeight: FontWeight.w700))),
          Wrap(spacing: AppSpace.xs, children: [
            EntityGuardedChip(EntityRef(EntityKind.course, x.courseId, label: x.courseName), maxWidth: AppWidth.chip),
            EntityGuardedChip(EntityRef(EntityKind.student, x.studentId, label: 'left_dev_student'.tr), maxWidth: AppWidth.chip),
          ]),
          if (narrow) badge,
        ]),
      ),
      if (!narrow) ...[AppSpace.gapXs, badge],
    ]);
    // the method's badge goes under the names on a small phone
    final who = LayoutBuilder(builder: (context, box) => whoRow(box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < AppWidth.chip * 1.5));
    final facts = _FactGrid(facts: [
      ('sender_name_label'.tr, x.senderName, false),
      if (x.senderPhone?.isNotEmpty ?? false) ('sender_phone_short'.tr, x.senderPhone!, true),
      if (x.transferReference?.isNotEmpty ?? false) ('reference_number'.tr, x.transferReference!, true),
      (t('وصل', 'Received'), agoText(x.submittedAt.toUtc(), DateTime.now().toUtc()), false),
    ]);
    final money = Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: kit.line, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (x.plan != null) _MoneyLine('plan_label'.tr, PlanKeys.titleKey(x.plan!).tr),
        if (x.coursePrice != null) _MoneyLine('transfer_course_price'.tr, finMoney(x.coursePrice!, x.currency)),
        if (fees != null) _MoneyLine('transfer_fees_total'.tr, finMoney(fees, x.currency)),
        if (x.plan != null || x.coursePrice != null || fees != null) const StuDashLine(gap: AppSpace.xs),
        _MoneyLine(t('المطلوب تحويله', 'To be transferred'), finMoney(x.amount, x.currency), strong: true),
      ]),
    );
    final proof = _ProofImage(key: const ValueKey('transfer_requests.proof_image'), url: x.proofImageUrl, onTap: () => _openImage(context));

    return SwipeRequestCard(
      itemId: x.paymentId,
      onApprove: () => _approve(context),
      onReject: () => _reject(context),
      onRemoved: () => context.read<TeacherTransfersProvider>().removeItem(x.paymentId),
      builder: (context, ctl) {
        final actions = _Answer(key: const ValueKey('transfer_requests.actions'), ctl: ctl);
        return AnimatedOpacity(
          duration: AppMotion.of(context).base,
          opacity: ctl.busy ? 0.65 : 1,
          child: AppCard(
            padding: const EdgeInsets.all(AppSpace.md),
            // the design's card: the receipt · who sent it · the amounts and the answer; one under another on a phone
            child: LayoutBuilder(
              builder: (context, box) => box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= _wide
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 3, child: proof),
                      AppSpace.gapMd,
                      Expanded(flex: 8, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [who, AppSpace.gapSm, facts])),
                      AppSpace.gapMd,
                      Expanded(flex: 5, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [money, AppSpace.gapSm, actions])),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      proof,
                      AppSpace.gapMd,
                      who,
                      AppSpace.gapSm,
                      facts,
                      AppSpace.gapSm,
                      money,
                      AppSpace.gapSm,
                      actions,
                    ]),
            ),
          ),
        );
      },
    );
  }

  static const double _wide = 860;
}

/// Accept (green) and Reject beside each other.
class _Answer extends StatelessWidget {
  const _Answer({super.key, required this.ctl});
  final SwipeCardController ctl;

  @override
  Widget build(BuildContext context) {
    final ok = context.colors.kit.ok;
    final fill = ensureContrast(ok.color, [context.colors.onHero]);
    return Row(children: [
      Expanded(
        child: AppPressScale(
          child: Material(
            color: fill,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: ctl.busy ? null : ctl.approve,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.check_rounded, size: AppIconSize.sm, color: context.colors.onHero),
                  AppSpace.gapXs,
                  Flexible(
                    child: Text('request_accept'.tr,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: context.colors.onHero, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
      AppSpace.gapSm,
      Expanded(
        child: AppButton.danger(
          dangerOutline: true,
          expand: true,
          onPressed: ctl.busy ? null : ctl.reject,
          icon: Icons.close_rounded,
          label: 'request_reject'.tr,
        ),
      ),
    ]);
  }
}

/// The sender's facts two by two: the name over its value; a copyable one copies on a tap.
class _FactGrid extends StatelessWidget {
  const _FactGrid({required this.facts});
  final List<(String label, String value, bool copy)> facts;

  @override
  Widget build(BuildContext context) {
    Widget cell((String, String, bool) f) {
      final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(f.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        Text(f.$2,
            textDirection: f.$3 ? TextDirection.ltr : null,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
      ]);
      if (!f.$3) return Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs), child: body);
      return Tooltip(
        message: t('نسخ', 'Copy'),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          onTap: () {
            Clipboard.setData(ClipboardData(text: f.$2));
            showAppNotice(t('تم النسخ', 'Copied'));
          },
          child: Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs), child: body),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < facts.length; i += 2) ...[
        if (i > 0) AppSpace.gapXs,
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: cell(facts[i])),
          AppSpace.gapSm,
          Expanded(child: i + 1 < facts.length ? cell(facts[i + 1]) : const SizedBox.shrink()),
        ]),
      ],
    ]);
  }
}

class _MoneyLine extends StatelessWidget {
  const _MoneyLine(this.label, this.value, {this.strong = false});
  final String label, value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong ? AppType.row(context).copyWith(fontWeight: FontWeight.w800) : AppType.meta(context).copyWith(color: context.colors.textDark);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(children: [
        Expanded(child: Text(label, style: strong ? style : AppType.meta(context))),
        AppSpace.gapXs,
        Text(value, maxLines: 1, style: style),
      ]),
    );
  }
}

class _ProofImage extends StatelessWidget {
  const _ProofImage({super.key, required this.url, required this.onTap});

  final String url;
  final VoidCallback onTap;

  static const double _height = 170;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: AppRadius.controlAll,
        child: Stack(
          children: [
            Image.network(
              url,
              height: _height,
              width: double.infinity,
              fit: BoxFit.cover,
              loadingBuilder: (_, child, progress) => progress == null
                  ? child
                  : Container(
                      height: _height,
                      alignment: Alignment.center,
                      color: c.divider.withValues(alpha: 0.4),
                      child: const SizedBox(
                        width: AppIconSize.lg,
                        height: AppIconSize.lg,
                        child: AppLoadingIndicator(showLogo: false),
                      ),
                    ),
              errorBuilder: (_, _, _) => Container(
                height: _height,
                alignment: Alignment.center,
                color: c.divider.withValues(alpha: 0.4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.broken_image_outlined,
                      color: c.textLight,
                      size: AppIconSize.xl,
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    Text('receipt_load_failed'.tr, style: c.caption),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.sm,
                  vertical: AppSpace.xs,
                ),
                decoration: BoxDecoration(
                  // a solid bar (Tea1Home transfers), readable over any receipt
                  color: c.heroShade.withValues(alpha: 0.7),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.search_rounded,
                      color: c.onHero,
                      size: AppIconSize.sm,
                    ),
                    const SizedBox(width: AppSpace.xxs),
                    Flexible(
                      child: Text(
                        'receipt_tap_to_zoom'.tr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label(context).copyWith(color: c.onHero),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// The reject sheet (Tea1Home?screen=reject): who is being turned down, the quick reasons as chips, the reason field
/// (a reason is always asked for: Reject stays off while it is empty). Pops the reason, or null on Cancel. Plain
/// values, so the layout harness and the renders draw it as it is.
class TransferRejectBody extends StatefulWidget {
  const TransferRejectBody({super.key, required this.title, required this.hint, required this.quickReasons, this.studentName});

  final String title, hint;
  final List<String> quickReasons;
  final String? studentName;

  @override
  State<TransferRejectBody> createState() => _TransferRejectBodyState();
}

class _TransferRejectBodyState extends State<TransferRejectBody> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final valid = _ctrl.text.trim().isNotEmpty;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(
            width: AppTouch.min,
            height: AppTouch.min,
            decoration: BoxDecoration(color: appTintOn(context, c.danger), borderRadius: AppRadius.controlAll),
            child: Icon(Icons.close_rounded, color: appInkOn(context, c.danger, appTintOn(context, c.danger)), size: AppIconSize.lg),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: Text(widget.title, style: AppType.headline(context))),
              if ((widget.studentName ?? '').isNotEmpty)
                Text(widget.studentName!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.md),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final r in widget.quickReasons)
            AppChoiceChip(label: r, selected: _ctrl.text == r, onTap: () => setState(() => _ctrl.text = r)),
        ]),
        const SizedBox(height: AppSpace.md),
        TextField(
          controller: _ctrl,
          minLines: 3,
          maxLines: 5,
          onChanged: (_) => setState(() {}),
          style: appFieldTextStyle(context),
          decoration: appFieldDecoration(context, hint: widget.hint),
        ),
        const SizedBox(height: AppSpace.md),
        Row(children: [
          Expanded(child: AppButton.secondary(label: 'cancel'.tr, onPressed: () => Navigator.pop(context))),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: AppButton.danger(
              key: const ValueKey('transfer_requests.reject_confirm'),
              label: 'reject'.tr,
              onPressed: valid ? () => Navigator.pop(context, _ctrl.text.trim()) : null,
            ),
          ),
        ]),
      ]),
    );
  }
}
