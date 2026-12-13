// lib/features/store/store_checkout.dart — the cart and the checkout sheet of the digital store (D-1333).
//
//   StoreCart             the items picked on this device (in memory; the tab's cart button shows its count)
//   StoreLibraryBus       bumped after a paid order: My Library reloads
//   showStoreCheckout     the sheet for a list of items: POST /store/quote → the lines, the sums, the method →
//                         POST /store/orders with an Idempotency-Key (one UUID per attempt; a new one when the
//                         method changes or after a failure). Card opens the provider's page exactly like the points
//                         top-up (openPointsPaymentPage: WebView on phones, iframe on the web, the result page's
//                         `#/payment/callback?…&store_order=<id>` pops it), then GET /store/orders/{id} is polled
//                         until paid / failed. Points and free settle at once.
//   StoreCheckoutView     the sheet's body with plain values (test/ui/store_layout_test.dart)
//
// An order is never shown as paid on the payment page's word: only the server's order status counts.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/payments/points/points_card_checkout.dart' show openPointsPaymentPage;
import 'package:flutter_education_app/features/store/store_api.dart';
import 'package:flutter_education_app/features/store/store_models.dart';
import 'package:flutter_education_app/features/payments/ads/ads_conversion.dart' as ads; // Alfaheem A-011
import 'package:flutter_education_app/features/store/store_widgets.dart';
import 'package:flutter_education_app/features/rewards/coupon_field.dart';
import 'package:flutter_education_app/features/rewards/rewards_models.dart' show CouponQuote, CouponTarget;

/// The items picked on this device. In memory: a cart is a few taps, not something to keep across launches.
class StoreCart extends ValueNotifier<List<StoreItem>> {
  StoreCart._() : super(const []);

  static final StoreCart instance = StoreCart._();

  bool contains(int id) => value.any((e) => e.id == id);

  void add(StoreItem item) {
    if (item.owned || contains(item.id)) return;
    value = [...value, item];
  }

  void remove(int id) => value = [for (final e in value) if (e.id != id) e];

  void removeAll(Iterable<int> ids) {
    final s = ids.toSet();
    value = [for (final e in value) if (!s.contains(e.id)) e];
  }

  void clear() => value = const [];
}

/// Bumped after a paid order so My Library (and an item page) reload.
class StoreLibraryBus {
  StoreLibraryBus._();

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void changed() => revision.value++;
}

/// Where the checkout stands.
enum StoreCheckoutPhase { quoting, ready, paying, confirming, paid, failed, waiting, error }

/// Opens the checkout for [items]. True once an order was paid.
Future<bool> showStoreCheckout(BuildContext context, List<StoreItem> items, {StoreApi? api}) async {
  final r = await showAppSheet<bool>(context, (_) => StoreCheckoutSheet(items: items, api: api ?? StoreApi()));
  return r == true;
}

class StoreCheckoutSheet extends StatefulWidget {
  const StoreCheckoutSheet({super.key, required this.items, required this.api});

  final List<StoreItem> items;
  final StoreApi api;

  @override
  State<StoreCheckoutSheet> createState() => _StoreCheckoutSheetState();
}

class _StoreCheckoutSheetState extends State<StoreCheckoutSheet> {
  StoreCheckoutPhase _phase = StoreCheckoutPhase.quoting;
  StoreQuote? _quote;
  StoreOrder? _order;
  String? _error;
  String _method = 'card';

  /// One key per checkout attempt; reset when the method changes or the server refused the attempt (never on a
  /// timeout / lost connection, D-1339).
  String? _key;

  /// Games v3 (CONTRACT §7): the applied coupon's code; money (card) only, never with points.
  String? _coupon;

  List<int> get _ids => [for (final i in widget.items) i.id];

  /// The coupon box applied [q] or took it off: the sums are quoted again with it, quietly (the box stays).
  Future<void> _onCoupon(CouponQuote? q) async {
    final code = q?.coupon.code;
    if (code == _coupon) return;
    setState(() {
      _coupon = code;
      _key = null; // another price is another attempt
    });
    try {
      final quote = await widget.api.quote(_ids, couponCode: code);
      if (mounted && _coupon == code) setState(() => _quote = quote);
    } catch (e) {
      if (mounted) showAppNotice(storeErrorText(e), error: true);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadQuote();
  }

  Future<void> _loadQuote() async {
    setState(() {
      _phase = StoreCheckoutPhase.quoting;
      _error = null;
    });
    try {
      final q = await widget.api.quote(_ids);
      if (!mounted) return;
      setState(() {
        _quote = q;
        _method = q.isFree ? 'free' : 'card';
        _phase = StoreCheckoutPhase.ready;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = storeErrorText(e);
        _phase = StoreCheckoutPhase.error;
      });
    }
  }

  void _pickMethod(String m) {
    if (m == _method) return;
    final dropCoupon = m != 'card' && _coupon != null;
    setState(() {
      _method = m;
      _key = null;
    });
    if (dropCoupon) _onCoupon(null); // a coupon is money off: never with points
  }

  Future<void> _pay() async {
    if (offlineBlocked()) return; // money is never queued on the device (D-1351)
    final key = _key ??= newIdempotencyKey();
    setState(() {
      _phase = StoreCheckoutPhase.paying;
      _error = null;
    });
    try {
      final a = await widget.api.order(_ids, method: _method, idempotencyKey: key, couponCode: _method == 'card' ? _coupon : null);
      if (!mounted) return;
      _order = a.order;
      if (a.order.paid) return _settled(a.order);
      final c = a.checkout;
      if (_method != 'card' || c == null || !c.canOpen) {
        _key = null;
        return setState(() {
          _phase = StoreCheckoutPhase.failed;
          _error = storeFailureText(a.order.failureCode);
        });
      }
      final status = await openPointsPaymentPage(context, c.url);
      if (!mounted) return;
      await _confirm(wait: status == 'cancelled' ? Duration.zero : const Duration(minutes: 2));
    } catch (e) {
      if (!mounted) return;
      if (storeDefiniteAnswer(e)) _key = null; // a lost answer keeps the key: the retry finds the same order
      if (storeErrorCode(e) == 'store_already_owned') {
        // paid before (another device, an earlier attempt): it is in the library already
        StoreCart.instance.removeAll(_ids);
        StoreLibraryBus.changed();
        showAppNotice(storeErrorText(e));
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        _error = storeErrorText(e);
        _phase = _quote == null ? StoreCheckoutPhase.error : StoreCheckoutPhase.ready;
      });
      showAppNotice(_error!, error: true);
    }
  }

  Future<void> _confirm({Duration wait = const Duration(seconds: 30)}) async {
    final id = _order?.id;
    if (id == null) return;
    setState(() => _phase = StoreCheckoutPhase.confirming);
    final o = await pollStoreOrder(() async => (await widget.api.orderById(id)).order, timeout: wait, cancelled: () => !mounted);
    if (!mounted) return;
    if (o != null && o.paid) return _settled(o);
    setState(() {
      _order = o ?? _order;
      if (o != null && o.done) {
        _key = null;
        _phase = StoreCheckoutPhase.failed;
        _error = storeFailureText(o.failureCode);
      } else {
        _phase = StoreCheckoutPhase.waiting;
      }
    });
  }

  void _settled(StoreOrder o) {
    if (o.method == 'card') ads.reportPurchase(transactionId: 'store-${o.id}', value: o.total, currency: o.currency); // Alfaheem A-011
    StoreCart.instance.removeAll(_ids);
    StoreLibraryBus.changed();
    setState(() {
      _order = o;
      _phase = StoreCheckoutPhase.paid;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(
      title: _phase == StoreCheckoutPhase.paid ? t('تم الشراء', 'Purchase complete') : t('إتمام الشراء', 'Checkout'),
      icon: Icons.shopping_bag_rounded,
      children: [
        StoreCheckoutView(
          phase: _phase,
          quote: _quote,
          items: widget.items,
          method: _method,
          pointsAllowed: _quote?.pointsTotal != null && !storePointsOff(),
          error: _error,
          onMethod: _pickMethod,
          coupon: _method == 'card' && _quote != null && !_quote!.isFree
              ? CouponField(
                  key: const ValueKey('store.checkout.coupon'),
                  target: CouponTarget.store,
                  itemIds: _ids,
                  enabled: _phase == StoreCheckoutPhase.ready,
                  startOpen: true,
                  onChanged: _onCoupon,
                )
              : null,
          onPay: storeBuyOff() ? null : _pay,
          onRetry: _quote == null ? _loadQuote : () => _confirm(),
          onDone: () => Navigator.of(context).pop(_phase == StoreCheckoutPhase.paid),
        ),
      ],
    );
  }
}

/// The checkout's body with plain values (Stu2Store `sheet=checkout`): the lines (a small book, the title and kind,
/// the price), the coupon box, the sums parted by dashed lines, the total in its box, the payment methods as cards
/// with a radio, ONE forward "ادفع …"; then the outcomes (`pay=wait / ok / fail / late`): a mark, a title, one line
/// and the buttons.
class StoreCheckoutView extends StatelessWidget {
  const StoreCheckoutView({
    super.key,
    required this.phase,
    this.quote,
    this.items = const [],
    this.method = 'card',
    this.pointsAllowed = false,
    this.error,
    this.onMethod,
    this.onPay,
    this.onRetry,
    this.onDone,
    this.onClose,
    this.coupon,
  });

  /// The coupon box (Games v3), drawn under the lines while paying by card; null = none.
  final Widget? coupon;

  final StoreCheckoutPhase phase;
  final StoreQuote? quote;

  /// The items being bought (their covers and kinds beside the quote's lines).
  final List<StoreItem> items;
  final String method;
  final bool pointsAllowed;
  final String? error;
  final ValueChanged<String>? onMethod;
  final VoidCallback? onPay, onRetry, onDone;

  /// The outcomes' second button ("إلغاء" / "لاحقًا"): closes the sheet; default [onDone].
  final VoidCallback? onClose;

  String _money(double v, String currency) => appDigits(storeShortMoney(v, currency));

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final q = quote;
    final paid = q == null
        ? null
        : method == 'points' && q.pointsTotal != null
            ? appDigits(t('${q.pointsTotal} نقطة', '${q.pointsTotal} points'))
            : _money(q.total, q.currency);
    final close = onClose ?? onDone;
    return switch (phase) {
      StoreCheckoutPhase.quoting => const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero),
      StoreCheckoutPhase.error => _outcome(context,
          mark: _mark(context, Icons.error_outline_rounded, kit.error),
          title: t('تعذّر تجهيز الطلب', 'The order could not be prepared'),
          body: error ?? t('أعد المحاولة.', 'Try again.'),
          primary: (t('أعد المحاولة', 'Try again'), onRetry)),
      StoreCheckoutPhase.paid => _outcome(context,
          mark: const AppInkCheck(size: AppSuccess.circle),
          title: 's7m_pay_ok'.tr,
          body: 's7m_pay_ok_msg'.tr,
          total: paid == null ? null : ('s7m_pay_paid'.tr, paid),
          primary: (t('افتح مكتبتي', 'Open My Library'), onDone)),
      StoreCheckoutPhase.failed => _outcome(context,
          mark: _mark(context, Icons.close_rounded, kit.error),
          title: 's7m_pay_fail'.tr,
          body: (error ?? '').trim().isNotEmpty ? error!.trim() : 's7m_pay_fail_msg'.tr,
          primary: ('s7m_pay_retry'.tr, onPay),
          secondary: ('s7m_pay_cancel'.tr, close)),
      StoreCheckoutPhase.confirming => _outcome(context,
          mark: SizedBox.square(
            dimension: AppSuccess.circle * .75,
            child: CircularProgressIndicator(
              strokeWidth: AppBorder.line * 2,
              color: kit.warm,
              backgroundColor: kit.track,
              value: AppMotion.of(context).off ? .3 : null,
            ),
          ),
          title: 's7m_pay_wait'.tr,
          body: 's7m_pay_wait_msg'.tr),
      StoreCheckoutPhase.waiting => _outcome(context,
          mark: _mark(context, Icons.schedule_rounded, kit.warn),
          title: 's7m_pay_late'.tr,
          body: 's7m_pay_late_msg'.tr,
          primary: ('s7m_pay_check'.tr, onRetry),
          secondary: ('s7m_pay_later'.tr, close)),
      StoreCheckoutPhase.ready || StoreCheckoutPhase.paying => _summary(context),
    };
  }

  Widget _dashes(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppBorder.focus),
        child: CustomPaint(
          size: const Size(double.infinity, AppBorder.hairline),
          painter: StoreDashPainter(context.colors.kit.line),
        ),
      );

  Widget _summary(BuildContext context) {
    final c = context.colors;
    final q = quote!;
    final busy = phase == StoreCheckoutPhase.paying;
    final byId = {for (final i in items) i.id: i};
    Widget kv(String label, String value, {Color? ink, Key? key}) => Padding(
          key: key,
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(label, style: AppType.body(context).copyWith(color: c.textMedium))),
            const SizedBox(width: AppSpace.sm),
            Text(value,
                textAlign: TextAlign.end,
                style: AppType.bodyStrong(context).copyWith(color: ink ?? c.textDark)),
          ]),
        );
    final payLabel = error != null && method == 'card'
        ? t('أعد المحاولة', 'Try again')
        : switch (method) {
            'free' => t('احصل عليه مجاناً', 'Get it free'),
            'points' => appDigits(t('ادفع ${q.pointsTotal} نقطة', 'Pay ${q.pointsTotal} points')),
            _ => t('ادفع ${_money(q.total, q.currency)}', 'Pay ${_money(q.total, q.currency)}'),
          };
    final sums = <Widget>[
      kv(t('المجموع قبل الضريبة', 'Subtotal before VAT'), _money(q.subtotal, q.currency)),
      if (q.couponDiscount > 0)
        kv(t('خصم القسيمة', 'Coupon discount'), '− ${_money(q.couponDiscount, q.currency)}',
            ink: appInk(context, c.success), key: const ValueKey('store.checkout.coupon_discount')),
      // the VAT line only where the server charged one (payments.md §2: no VAT for a payer it does not apply to)
      if (q.vatAmount > 0 || q.vatPercent > 0)
        kv(
            appDigits(
                '${t('ضريبة القيمة المضافة', 'VAT')} ${StorePrice(net: 0, vat: 0, gross: 0, currency: '', vatPercent: q.vatPercent).vatPercentText}'),
            _money(q.vatAmount, q.currency)),
    ];
    return Column(
      key: const ValueKey('store.checkout.summary'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final l in q.lines) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Row(children: [
              if (byId[l.itemId] != null) ...[
                SizedBox(
                  width: AppTouch.min,
                  child: AspectRatio(aspectRatio: 3 / 4, child: StoreBookCover(item: byId[l.itemId]!, mini: true)),
                ),
                const SizedBox(width: AppSpace.sm),
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                  Text(
                    [
                      if (byId[l.itemId] != null) storeKindLabel(byId[l.itemId]!.kind),
                      if (l.vatExempt) t('معفى من الضريبة', 'VAT exempt'),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context),
                  ),
                ]),
              ),
              const SizedBox(width: AppSpace.sm),
              Text(_money(l.gross, q.currency), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            ]),
          ),
          _dashes(context),
        ],
        if (coupon != null) ...[
          const SizedBox(height: AppSpace.md),
          coupon!,
        ],
        const SizedBox(height: AppSpace.sm),
        for (final (i, s) in sums.indexed) ...[if (i > 0) _dashes(context), s],
        const SizedBox(height: AppSpace.sm),
        Container(
          key: const ValueKey('store.checkout.total'),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          decoration: BoxDecoration(color: c.kit.primaryTone.tint, borderRadius: BorderRadius.circular(AppRadius.nav)),
          child: Row(children: [
            Expanded(child: Text(t('الإجمالي', 'Total'), style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
            Text(_money(q.total, q.currency), style: AppType.figure(context).copyWith(color: c.textDark, fontWeight: FontWeight.w800)),
          ]),
        ),
        if (!q.isFree) ...[
          const SizedBox(height: AppSpace.md),
          AppFieldLabel(t('طريقة الدفع', 'Pay with')),
          StorePayOption(
            key: const ValueKey('store.checkout.card'),
            icon: Icons.credit_card_rounded,
            title: t('بطاقة', 'Card'),
            subtitle: 's7m_pay_card_sub'.tr,
            selected: method == 'card',
            onTap: () => onMethod?.call('card'),
          ),
          if (pointsAllowed) ...[
            const SizedBox(height: AppSpace.xs),
            StorePayOption(
              key: const ValueKey('store.checkout.points'),
              icon: Icons.toll_rounded,
              title: t('النقاط', 'Points'),
              subtitle: appDigits('s7m_pay_points_sub'.tr.replaceAll('{n}', '${q.pointsTotal}')),
              selected: method == 'points',
              onTap: () => onMethod?.call('points'),
            ),
          ],
        ],
        if (error != null) ...[
          const SizedBox(height: AppSpace.sm),
          AppBanner(icon: Icons.error_outline_rounded, text: error!, color: c.danger),
        ],
        const SizedBox(height: AppSpace.lg),
        if (onPay == null)
          AppBanner(icon: Icons.block_rounded, text: t('الشراء متوقف حالياً', 'Buying is switched off right now'), color: c.warning)
        else
          AppButton.hot(
            key: const ValueKey('store.checkout.pay'),
            label: payLabel,
            expand: true,
            size: AppButtonSize.lg,
            busy: busy,
            onPressed: busy ? null : onPay,
          ),
      ],
    );
  }

  Widget _mark(BuildContext context, IconData icon, KitTone tone) => AppPop(
        child: Container(
          width: AppSuccess.circle,
          height: AppSuccess.circle,
          decoration: BoxDecoration(shape: BoxShape.circle, color: tone.tint),
          child: Icon(icon, color: tone.ink, size: AppIconSize.hero),
        ),
      );

  Widget _outcome(
    BuildContext context, {
    required Widget mark,
    required String title,
    required String body,
    (String, String)? total,
    (String, VoidCallback?)? primary,
    (String, VoidCallback?)? secondary,
  }) {
    final c = context.colors;
    return Column(
      key: ValueKey('store.checkout.${phase.name}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: AppSpace.lg),
        Center(child: mark),
        AppSpace.gapMd,
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(title, textAlign: TextAlign.center, style: AppType.section(context).copyWith(fontSize: 19)),
        ),
        AppSpace.gapXs,
        Text(body,
            textAlign: TextAlign.center,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(context).copyWith(color: c.textMedium)),
        if (total != null) ...[
          AppSpace.gapMd,
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
            decoration: BoxDecoration(color: c.kit.primaryTone.tint, borderRadius: BorderRadius.circular(AppRadius.nav)),
            child: Row(children: [
              Expanded(child: Text(total.$1, style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
              Text(total.$2, style: AppType.figure(context).copyWith(color: c.textDark, fontWeight: FontWeight.w800)),
            ]),
          ),
        ],
        if (primary != null) ...[
          AppSpace.gapLg,
          LayoutBuilder(builder: (context, box) {
            final main = AppButton.primary(
                key: ValueKey('store.checkout.${phase.name}.primary'),
                label: primary.$1,
                expand: true,
                size: AppButtonSize.lg,
                onPressed: primary.$2);
            if (secondary == null) return main;
            final second = AppButton.ghost(label: secondary.$1, size: AppButtonSize.lg, expand: true, onPressed: secondary.$2);
            // side by side (the design's footer) where both fit, else stacked
            if (box.maxWidth < 300 || MediaQuery.textScalerOf(context).scale(10) > 12) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [main, AppSpace.gapXs, second]);
            }
            return Row(children: [
              Expanded(flex: 2, child: main),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: second),
            ]);
          }),
        ],
      ],
    );
  }
}

/// A payment method as a card (Stu2Store `.st-pay`): the radio, the glyph, the name and one line under it; the
/// picked one in the warm tone with a soft ring.
class StorePayOption extends StatelessWidget {
  const StorePayOption({
    super.key,
    required this.icon,
    required this.title,
    required this.selected,
    this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final warm = c.kit.warmTone;
    final shape = BorderRadius.circular(AppRadius.nav);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: subtitle == null ? title : '$title, $subtitle',
      excludeSemantics: true,
      child: AppJelly(
        child: AnimatedContainer(
          duration: AppMotion.of(context).fast,
          decoration: BoxDecoration(
            color: selected ? Color.alphaBlend(warm.tint.withValues(alpha: .45), c.cardBg) : c.cardBg,
            borderRadius: shape,
            border: Border.all(color: selected ? warm.color : c.kit.line, width: AppBorder.strong),
            boxShadow: selected ? [BoxShadow(color: warm.color.withValues(alpha: .25), spreadRadius: AppBorder.line)] : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: shape,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.primary),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
                  child: Row(children: [
                    Container(
                      width: AppIconSize.md,
                      height: AppIconSize.md,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: selected ? warm.color : c.kit.fieldEdge, width: AppBorder.focus),
                      ),
                      child: selected
                          ? Center(
                              child: Container(
                                width: AppSpace.sm,
                                height: AppSpace.sm,
                                decoration: BoxDecoration(shape: BoxShape.circle, color: warm.color),
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Icon(icon, size: AppIconSize.md, color: c.textDark),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(title, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                        if (subtitle != null)
                          Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A dashed hairline (the checkout's separators).
class StoreDashPainter extends CustomPainter {
  const StoreDashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.hairline;
    const dash = AppSpace.xxs, gap = AppSpace.xxs;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(Offset(x, 0), Offset(x + dash, 0), p);
    }
  }

  @override
  bool shouldRepaint(StoreDashPainter old) => old.color != color;
}
