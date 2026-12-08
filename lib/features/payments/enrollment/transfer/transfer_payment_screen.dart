/// transfer_payment_screen.dart — bank-transfer / InstaPay proof submission.
///
/// Open from the enrollment method picker:
///   final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
///     builder: (_) => TransferPaymentScreen(
///       courseId: course.id, method: 'bank_transfer',
///       plan: enroll.selectedPlan,
///       amount: quote.total, currencySymbol: enroll.currencySymbol)));
///   if (ok == true) enroll.setStep(EnrollStep.pending);
///
/// Needs the `image_picker` package (add to pubspec.yaml if not present).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/widget/clickable_text.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart' show SdHeroList;
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_widgets.dart';
import 'package:flutter_education_app/features/payments/enrollment/transfer/transfer_payment_provider.dart';
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;

class TransferPaymentScreen extends StatelessWidget {
  final int courseId;
  final String method; // "bank_transfer" | "instapay"
  final String plan; // "monthly" | "six_months" | "yearly" — sent with the proof
  final double amount; // the quote TOTAL (plan price + fees) the student must transfer
  final String currencySymbol;

  /// Above the hero's title.
  final String? courseTitle;

  const TransferPaymentScreen({
    this.courseTitle,
    super.key,
    required this.courseId,
    required this.method,
    required this.plan,
    required this.amount,
    required this.currencySymbol,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) =>
      TransferPaymentProvider(courseId: courseId, method: method, plan: plan)
        ..loadDetails(),
      child: _TransferView(amount: amount, currencySymbol: currencySymbol, courseTitle: courseTitle),
    );
  }
}

class _TransferView extends StatefulWidget {
  final double amount;
  final String currencySymbol;
  final String? courseTitle;

  const _TransferView({required this.amount, required this.currencySymbol, this.courseTitle});

  @override
  State<_TransferView> createState() => _TransferViewState();
}

class _TransferViewState extends State<_TransferView> {
  final _senderNameCtrl = TextEditingController();
  final _senderPhoneCtrl = TextEditingController();
  final _referenceCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  // ── Smart "send within 2 minutes" attention timer ──────────────────────
  // Starts counting down the moment the screen is shown (the assumption is
  // the transfer to the bank/InstaPay account is made right after seeing the
  // receiving details). The banner escalates from a neutral warning to an
  // urgent one, and finally to an "expired" state, without blocking submit.
  // The length of the window is set by the ADMIN per method (Admin → Payment methods →
  // requirements.transfer_window_minutes; 0 = no timer), so the countdown can only start once the
  // method's details have been loaded.
  int _totalSeconds = 0;
  int _remainingSeconds = 0;
  bool _timerStarted = false;
  Timer? _warningTimer;

  void _startTimer(int minutes) {
    _timerStarted = true;
    _totalSeconds = minutes * 60;
    _remainingSeconds = _totalSeconds;
    if (_totalSeconds <= 0) return; // admin turned the timer off
    _warningTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remainingSeconds <= 0) {
        timer.cancel();
        return;
      }
      setState(() => _remainingSeconds--);
    });
  }

  @override
  void dispose() {
    _warningTimer?.cancel();
    _senderNameCtrl.dispose();
    _senderPhoneCtrl.dispose();
    _referenceCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(TransferPaymentProvider p) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked != null) await p.setProofImage(picked);
  }

  Future<void> _submit(TransferPaymentProvider p) async {
    if (!_formKey.currentState!.validate()) return;
    final details = p.details;
    if (details != null && _amountProblem(details.requirementsFor(p.isBankTransfer)) != null) return;
    final ok = await p.submit(
      senderName: _senderNameCtrl.text.trim(),
      senderPhone: _senderPhoneCtrl.text.trim(),
      transferReference: _referenceCtrl.text.trim(),
    );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  /// The amount the student has to transfer must be inside the admin's min / max for this method.
  String? _amountProblem(TransferRequirements r) {
    String money(double v) => enrollMoney(v, widget.currencySymbol);
    final min = r.minAmount, max = r.maxAmount;
    if (min != null && widget.amount < min) {
      return 'transfer_amount_below_min'.tr.replaceAll('{amount}', money(min));
    }
    if (max != null && widget.amount > max) {
      return 'transfer_amount_above_max'.tr.replaceAll('{amount}', money(max));
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<TransferPaymentProvider>();
    final d = p.details;
    // What the ADMIN requires for the method the student picked (Admin → Payment methods).
    final req = d?.requirementsFor(p.isBankTransfer) ?? const TransferRequirements();
    final amountProblem = d == null ? null : _amountProblem(req);
    if (d != null && !_timerStarted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_timerStarted) setState(() => _startTimer(req.transferWindowMinutes));
      });
    }

    return EnrollScaffold(
      child: Column(
        children: [
          enrollAppBar(p.isBankTransfer ? 'transfer_bank_title'.tr : 'transfer_instapay_title'.tr),
          Expanded(
            // redesign S-D (Stu2Money `screen=transfer`): the hero says what to do, one card rides up over it
            child: d == null
                ? const Padding(padding: AppSpace.card, child: AppListSkeleton(items: 4, withAvatar: false))
                : TransferPaymentBody(
                    details: d,
                    isBankTransfer: p.isBankTransfer,
                    amount: widget.amount,
                    currencySymbol: widget.currencySymbol,
                    requirements: req,
                    formKey: _formKey,
                    senderName: _senderNameCtrl,
                    senderPhone: _senderPhoneCtrl,
                    reference: _referenceCtrl,
                    amountProblem: amountProblem,
                    remainingSeconds: _remainingSeconds,
                    totalSeconds: _totalSeconds,
                    proofBytes: p.proofImage == null ? null : p.proofImageBytes,
                    onPickImage: () => _pickImage(p),
                    failure: p.step == TransferSubmitStep.failed ? p.failureReason : null,
                    courseTitle: widget.courseTitle,
                    submitting: p.step == TransferSubmitStep.submitting,
                    onSubmit: amountProblem != null ? null : () => _submit(p),
                  ),
          ),
          EnrollConfirmBar(
            label: 'c1_en_send_receipt'.tr,
            loading: p.step == TransferSubmitStep.submitting,
            onTap: (d == null || amountProblem != null) ? null : () => _submit(p),
            amountLabel: 'sd13_kv_amount'.tr,
            amount: enrollMoney(widget.amount, widget.currencySymbol),
          ),
        ],
      ),
    );
  }
}

/// The transfer page's body over plain values (Stu2Money screen=transfer): the hero ("Transfer the amount by bank",
/// "then upload a photo of the receipt"), then one card: 1. the receiving account as rows with a copy button each and
/// the amount, the time window, 2. the receipt photo and the sender's details.
class TransferPaymentBody extends StatelessWidget {
  const TransferPaymentBody({
    super.key,
    required this.details,
    required this.isBankTransfer,
    required this.amount,
    required this.currencySymbol,
    required this.formKey,
    required this.senderName,
    required this.senderPhone,
    required this.reference,
    this.requirements = const TransferRequirements(),
    this.amountProblem,
    this.remainingSeconds = 0,
    this.totalSeconds = 0,
    this.proofBytes,
    this.onPickImage,
    this.failure,
    this.courseTitle,
    this.submitting = false,
    this.onSubmit,
  });

  final String? courseTitle;
  final bool submitting;
  final VoidCallback? onSubmit;

  final TransferMethodDetails details;
  final bool isBankTransfer;
  final double amount;
  final String currencySymbol;
  final TransferRequirements requirements;
  final GlobalKey<FormState> formKey;
  final TextEditingController senderName, senderPhone, reference;
  final String? amountProblem;
  final int remainingSeconds, totalSeconds;
  final Uint8List? proofBytes;
  final VoidCallback? onPickImage;
  final String? failure;

  /// "Label *" when the admin made the field mandatory, "Label (optional)" otherwise.
  String _fieldLabel(String key, bool required) => required ? '${key.tr} *' : '${key.tr} (${'optional'.tr})';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = isBankTransfer
        ? {
            'account_name_row_label'.tr: details.accountName,
            'bank_name_row_label'.tr: details.bankName,
            'iban_row_label'.tr: details.iban,
            'swift_row_label'.tr: details.swiftCode,
          }
        : {'instapay_id_row_label'.tr: details.instapayId};
    final instructions = isBankTransfer ? details.bankInstructions : details.instapayInstructions;
    final req = requirements;
    // the step's number in a small round badge, then its words (never "1." run into Arabic text)
    Widget step(String n, String key) => Row(children: [
          Container(
            width: AppIconSize.lg,
            height: AppIconSize.lg,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.kit.hotTone.tint, shape: BoxShape.circle),
            child: Text(appDigits(n), style: AppType.label(context).copyWith(color: c.kit.hotTone.ink, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(key.tr, style: AppType.section(context))),
        ]);
    final wide = enrollWide(context);
    final account = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      step('1', 'sd2_transfer_step1'),
      AppSpace.gapSm,
      for (final e in rows.entries)
        if (e.value != null && e.value!.isNotEmpty) ...[
          _CopyRow(label: e.key, value: e.value!, ltr: e.key == 'iban_row_label'.tr || e.key == 'swift_row_label'.tr),
          AppSpace.gapSm,
        ],
      _AmountRow(amount: amount, currencySymbol: currencySymbol),
      if (instructions != null && instructions.isNotEmpty) ...[
        AppSpace.gapSm,
        ClickableText(text: instructions),
      ],
      if (amountProblem != null) ...[
        AppSpace.gapMd,
        _AmountProblemBanner(message: amountProblem!),
      ],
    ]);
    final receipt = Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (totalSeconds > 0) ...[
          _TransferTimeWarningBanner(remainingSeconds: remainingSeconds, totalSeconds: totalSeconds),
          AppSpace.gapMd,
        ],
        step('2', 'sd2_transfer_step2'),
        AppSpace.gapSm,
        _ProofImagePicker(bytes: proofBytes, onTap: onPickImage),
        AppSpace.gapMd,
        TextFormField(
          controller: senderName,
          decoration: InputDecoration(labelText: 'sender_name_label'.tr),
          validator: (v) => (v == null || v.trim().isEmpty) ? 'required'.tr : null,
        ),
        AppSpace.gapSm,
        TextFormField(
          controller: senderPhone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: _fieldLabel('sender_phone_field', req.requireSenderPhone)),
          validator: (v) => (req.requireSenderPhone && (v == null || v.trim().isEmpty)) ? 'required'.tr : null,
        ),
        AppSpace.gapSm,
        TextFormField(
          controller: reference,
          decoration: InputDecoration(
            labelText: _fieldLabel(isBankTransfer ? 'bank_reference_field' : 'instapay_reference_field', req.requireTransferReference),
          ),
          validator: (v) => (req.requireTransferReference && (v == null || v.trim().isEmpty)) ? 'required'.tr : null,
        ),
        if (failure != null) ...[
          AppSpace.gapSm,
          Text(failure!, style: AppType.body(context).copyWith(color: c.danger)),
        ],
      ]),
    );
    final card = AppCard(
      padding: AppSpace.card,
      child: Form(
        key: formKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          EnrollColumns(main: account, side: receipt),
          if (wide) EnrollInlineAction(label: 'c1_en_send_receipt'.tr, loading: submitting, onTap: onSubmit),
        ]),
      ),
    );
    return SdHeroList(
      width: AppWidth.wide,
      hero: AppHero(
        leading: EnrollBook(name: courseTitle ?? ''),
        kicker: courseTitle,
        title: isBankTransfer ? 'sd_transfer_title'.tr : 'transfer_instapay_title'.tr,
        subtitle: 'sd_transfer_sub'.tr,
        wipe: false,
      ),
      children: [card],
    );
  }
}

/// One line of the receiving account: its label over the value, and a round copy button (the value goes to the
/// clipboard and a notice says so).
class _CopyRow extends StatelessWidget {
  const _CopyRow({required this.label, required this.value, this.ltr = false});

  final String label, value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.sm, AppSpace.sm, AppSpace.sm),
      decoration: BoxDecoration(
        color: c.inputBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: AppType.meta(context)),
            const SizedBox(height: AppSpace.xxs),
            // an IBAN is read in one piece: it shrinks to the line instead of breaking
            ltr
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: SelectableText(value, maxLines: 1, textDirection: TextDirection.ltr, style: AppType.bodyStrong(context)),
                  )
                : SelectableText(value, style: AppType.bodyStrong(context)),
          ]),
        ),
        const SizedBox(width: AppSpace.sm),
        Semantics(
          button: true,
          label: '${'sd2_copy'.tr} $label',
          child: ExcludeSemantics(
            child: Material(
              color: c.cardBg,
              shape: CircleBorder(side: BorderSide(color: c.kit.line, width: AppBorder.hairline)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: value));
                  showAppNotice('sd2_copied'.tr);
                },
                child: SizedBox.square(
                  dimension: AppTouch.min,
                  child: Icon(Icons.copy_rounded, size: AppIconSize.md, color: c.kit.hotTone.ink),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The amount to transfer: the label, and the figure at the end.
class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.amount, required this.currencySymbol});

  final double amount;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('sd13_kv_amount'.tr, style: AppType.meta(context)),
            Text('sd13_vat_included'.tr, style: AppType.meta(context)),
          ]),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Text(enrollMoney(amount, currencySymbol),
                style: AppType.figure(context).copyWith(color: c.textDark)),
          ),
        ),
      ]),
    );
  }
}

class _AmountProblemBanner extends StatelessWidget {
  final String message;

  const _AmountProblemBanner({required this.message});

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
        Expanded(child: Text(message, style: c.caption.copyWith(color: c.danger, height: 1.5))),
      ]),
    );
  }
}

/// A live, self-updating attention banner that reminds the user to submit
/// the transfer proof within [totalSeconds] of sending the money.
///
/// It has three states:
///  • Normal  (> 30s left)  — a calm amber reminder with a live countdown.
///  • Urgent  (<= 30s left) — turns red and adds a pulsing icon.
///  • Expired (0s left)     — swaps the countdown for a clear "time's up"
///    message, still allowing submission (never blocks the user).
class _TransferTimeWarningBanner extends StatefulWidget {
  final int remainingSeconds;
  final int totalSeconds;

  const _TransferTimeWarningBanner({
    required this.remainingSeconds,
    required this.totalSeconds,
  });

  @override
  State<_TransferTimeWarningBanner> createState() =>
      _TransferTimeWarningBannerState();
}

class _TransferTimeWarningBannerState
    extends State<_TransferTimeWarningBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  )..repeat(reverse: true);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncMotionLoop(context, _pulseController, reverse: true); // reduce motion parks this decorative loop
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final remaining = widget.remainingSeconds;
    final expired = remaining <= 0;
    final urgent = remaining <= 30 && !expired;

    final minutes = remaining ~/ 60;
    final seconds = remaining % 60;
    // the hot tone while there is time, the error tone when it is short or over (Stu2Money screen=transfer)
    final tone = (urgent || expired) ? c.kit.error : c.kit.hotTone;
    final ink = appInkOn(context, tone.ink, tone.tint);
    Widget figure(int v, String label) => Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(appDigits(v.toString().padLeft(2, '0')), style: AppType.display(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
            Text(label, style: AppType.meta(context).copyWith(color: ink)),
          ]),
        );
    Widget icon = Icon(expired ? Icons.error_rounded : Icons.timer_rounded, color: ink, size: AppIconSize.md);
    if (urgent || expired) icon = FadeTransition(opacity: _pulseController, child: icon);
    return AnimatedContainer(
      duration: AppMotion.of(context).fast,
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      // the words, and the minutes and seconds at the end (under the words when the row is narrow)
      child: LayoutBuilder(builder: (context, box) {
        final warning = expired
            ? 'transfer_time_expired'.tr
            : 'transfer_time_warning_n'.tr.replaceAll('{time}', '${appNumber(widget.totalSeconds ~/ 60)} ${'minutes'.tr}');
        // while there is time: the seat is held (title) with the warning under it, no icon (Stu2Money `.mn-hold`)
        final calm = !urgent && !expired;
        final line = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!calm) ...[icon, const SizedBox(width: AppSpace.sm)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (calm) Text('sd13_timer_title'.tr, style: AppType.section(context).copyWith(color: ink)),
              Text(
                warning,
                style: calm
                    ? AppType.meta(context).copyWith(color: ink)
                    : AppType.body(context).copyWith(color: ink, fontWeight: FontWeight.w600),
              ),
            ]),
          ),
        ]);
        if (expired) return line;
        final figures = Row(mainAxisSize: MainAxisSize.min, children: [figure(minutes, 'sd2_minutes'.tr), figure(seconds, 'sd2_seconds'.tr)]);
        if (calm) {
          // Stu2Money `.mn-hold`: the title and the figures on one row, the reminder under them
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('sd13_timer_title'.tr, style: AppType.section(context).copyWith(color: ink))),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: figures)),
            ]),
            Text(warning, style: AppType.meta(context).copyWith(color: ink)),
          ]);
        }
        if (box.maxWidth < AppWidth.control) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            line,
            const SizedBox(height: AppSpace.xs),
            Align(alignment: AlignmentDirectional.centerEnd, child: FittedBox(fit: BoxFit.scaleDown, child: figures)),
          ]);
        }
        return Row(children: [Expanded(child: line), figures]);
      }),
    );
  }
}

class _ProofImagePicker extends StatelessWidget {
  final Uint8List? bytes;
  final VoidCallback? onTap;

  const _ProofImagePicker({required this.onTap, required this.bytes});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.hotTone;
    final b = bytes;
    return Semantics(
      button: true,
      label: b == null ? 'tap_attach_receipt'.tr : 'sd2_receipt_change'.tr,
      child: InkWell(
        key: const ValueKey('transfer.proof'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        child: Container(
          foregroundDecoration: ShapeDecoration(shape: _DashedShape(color: c.kit.hotA, radius: AppRadius.tile)),
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            color: tone.tint.withValues(alpha: .35),
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Row(children: [
            Container(
              width: AppTouch.primary + AppSpace.md,
              height: AppTouch.primary + AppSpace.md,
              decoration: BoxDecoration(
                color: c.cardBg,
                borderRadius: BorderRadius.circular(AppRadius.chip),
                border: Border.all(color: c.kit.line, width: AppBorder.hairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: b == null
                  ? Icon(Icons.add_a_photo_rounded, color: c.textLight, size: AppIconSize.lg)
                  : Image.memory(b, fit: BoxFit.cover),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(b == null ? 'transfer_receipt_image_label'.tr : 'sd2_receipt_ready'.tr, style: AppType.bodyStrong(context)),
                const SizedBox(height: AppSpace.xxs),
                Text(b == null ? 'tap_attach_receipt'.tr : 'sd2_receipt_change'.tr,
                    style: AppType.meta(context).copyWith(color: b == null ? c.textMedium : tone.ink, fontWeight: b == null ? null : FontWeight.w600)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A dashed rounded outline (the receipt dropzone's edge, Stu2Money `.mn-drop`).
class _DashedShape extends ShapeBorder {
  const _DashedShape({required this.color, required this.radius});

  final Color color;
  final double radius;

  static const double _dash = AppSpace.sm, _gap = AppSpace.xs;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    for (final m in getOuterPath(rect.deflate(AppBorder.strong / 2)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += _dash + _gap) {
        canvas.drawPath(m.extractPath(d, d + _dash), p);
      }
    }
  }

  @override
  ShapeBorder scale(double t) => this;
}
