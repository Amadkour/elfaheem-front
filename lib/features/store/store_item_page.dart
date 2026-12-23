// lib/features/store/store_item_page.dart — one store item (D-1333): cover, kind, title, the price as net / VAT /
// gross with the currency and the points price, a preview, Buy and Add to cart.
//
//   StoreItemPage     loads GET /api/v1/store/items/{id}; Buy goes through GuestGuard with the pending intent
//                     `buy_store_item` (a guest signs in and lands back here with the checkout open, D-1324);
//                     [openCheckout] = that resume, done only by [storeResumeAction]'s rules
//   StoreItemView     the page's body with plain values (test/ui/store_layout_test.dart)
//   storeResumeAction what a resumed `buy_store_item` may do: nothing with the tab off, the page alone when the item
//                     is owned or buying is off, the page with its checkout otherwise
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/notify_me.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/routing/pending_intent.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/store/store_api.dart';
import 'package:flutter_education_app/features/store/store_checkout.dart';
import 'package:flutter_education_app/features/store/store_library.dart';
import 'package:flutter_education_app/features/store/store_models.dart';
import 'package:flutter_education_app/features/store/store_widgets.dart';
import 'package:flutter_education_app/features/home/student/library_saves.dart' show LibrarySaveButton;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/core/share/external_link.dart' show openExternalLink;

/// What a resumed "buy this item" may open.
enum StoreResumeAction { none, page, checkout }

/// The store tab off → nothing; the item owned, or buying off → its page only; else the page with its checkout.
/// [owned] null = not known yet (the page decides once the item is loaded).
StoreResumeAction storeResumeAction({bool? owned, List<String> disabled = const []}) {
  if (disabled.contains(kStoreTabKey)) return StoreResumeAction.none;
  if (owned == true || storeBuyOff(disabled)) return StoreResumeAction.page;
  return StoreResumeAction.checkout;
}

/// MyAuthProvider.resumePendingIntent's `buy_store_item`: opens the item page, with its checkout when allowed.
Future<void> resumeStoreBuy(NavigatorState nav, PendingIntent intent, {List<String>? disabled}) async {
  final id = int.tryParse(intent.id);
  if (id == null || !nav.mounted) return;
  final action = storeResumeAction(disabled: disabled ?? AppConfig.disableList);
  if (action == StoreResumeAction.none) return;
  nav.push(MaterialPageRoute<void>(
    settings: RouteSettings(name: '/store/$id'),
    builder: (_) => StoreItemPage(itemId: id, openCheckout: action == StoreResumeAction.checkout),
  ));
}

class StoreItemPage extends StatefulWidget {
  const StoreItemPage({super.key, required this.itemId, this.initial, this.openCheckout = false, this.api});

  final int itemId;

  /// The browse card, drawn while the full item loads.
  final StoreItem? initial;

  /// Open the checkout once loaded (a guest's resumed "buy"), unless [storeResumeAction] says no.
  final bool openCheckout;
  final StoreApi? api;

  @override
  State<StoreItemPage> createState() => _StoreItemPageState();
}

class _StoreItemPageState extends State<StoreItemPage> {
  late final StoreApi _api = widget.api ?? StoreApi();
  StoreItem? _item;
  List<StoreItem> _more = const [];
  bool _loading = true;
  String? _error;
  bool _offline = false;
  bool _resumed = false;

  @override
  void initState() {
    super.initState();
    _item = widget.initial;
    StoreCart.instance.addListener(_changed);
    _load();
  }

  @override
  void dispose() {
    StoreCart.instance.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _offline = false;
    });
    try {
      final it = await _api.item(widget.itemId);
      if (!mounted) return;
      setState(() {
        _item = it;
        _loading = false;
      });
      unawaited(_loadMore(it));
      if (widget.openCheckout && !_resumed) {
        _resumed = true;
        if (storeResumeAction(owned: it.owned, disabled: AppConfig.disableList) == StoreResumeAction.checkout) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _buy();
          });
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = storeErrorText(e);
        _offline = isConnectionFailure(e);
        _loading = false;
      });
    }
  }

  /// "More from the store": the same subject first; nothing is drawn when it fails or is empty.
  Future<void> _loadMore(StoreItem it) async {
    try {
      final r = await _api.items(StoreQuery(subjectId: it.subjectId), limit: 8);
      if (mounted) setState(() => _more = [for (final x in r.items) if (x.id != it.id) x].take(4).toList());
    } catch (_) {}
  }

  void _openOther(StoreItem it) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: RouteSettings(name: '/store/item/${it.id}'),
        builder: (_) => StoreItemPage(itemId: it.id, api: _api),
      ));

  Future<void> _buy() async {
    final it = _item;
    if (it == null || offlineBlocked()) return; // money is never queued on the device (D-1351)
    final paid = await showStoreCheckout(context, [it], api: _api);
    if (!paid || !mounted) return;
    _load();
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/store/library'),
      builder: (_) => StoreLibraryPage(api: _api),
    ));
  }

  void _onBuy() {
    final it = _item;
    if (it == null) return;
    GuestGuard.run(
      context,
      _buy,
      reasonKey: 'guest_reason_generic',
      intent: PendingIntent(kind: PendingIntentKind.buyStoreItem, id: '${it.id}'),
    );
  }

  void _toggleCart() {
    final it = _item;
    if (it == null) return;
    final cart = StoreCart.instance;
    if (cart.contains(it.id)) {
      cart.remove(it.id);
    } else {
      cart.add(it);
      showAppNotice(t('أُضيف إلى السلة', 'Added to the cart'));
    }
  }

  Future<void> _preview() async {
    final u = Uri.tryParse(_item?.previewUrl ?? '');
    if (u == null) return;
    await openExternalLink(u.toString(), failText: t('تعذّر فتح المعاينة', 'The preview could not be opened'));
  }

  @override
  Widget build(BuildContext context) {
    final it = _item;
    return SdArea(area: AppArea.store, child: BasePage(
      width: AppWidth.content,
      // the item's title is the page's headline; the header names the place (a long title broke it in two, D-1339)
      appBar: ScreenAppBar(title: it == null ? t('المتجر', 'Store') : storeKindLabel(it.kind), helpPageId: 'store.item', onRefresh: _load),
      child: SafeArea(
        child: it == null
            ? (_loading
                ? const AppListSkeleton(items: 4)
                : _offline
                    ? AppNeedsConnection(onRetry: _load)
                    : AppErrorState(message: _error, onRetry: _load))
            : StoreItemView(
                item: it,
                more: _more,
                onOpenMore: _openOther,
                inCart: StoreCart.instance.contains(it.id),
                buyOff: storeBuyOff(),
                notify: NotifyMeButton(kind: NotifyMeKind.storeBuying, label: 'w3_notify_store'.tr, expand: true),
                onBuy: _onBuy,
                onToggleCart: _toggleCart,
                onPreview: it.previewUrl == null || it.previewIsImage ? null : _preview,
              ),
      ),
    ));
  }
}

/// The page's body with plain values (Stu2Store `screen=item`): the store hero with the big book on its start side,
/// the kind tag, the title and the pages / size; then (side by side from [_twoFrom]) the about card with its figures
/// and the preview, and the buy column: the price box (sun) with ONE forward button, the cart and the preview link,
/// then what you get. Buying off (`state=off`): the warning note instead of the buttons.
class StoreItemView extends StatelessWidget {
  const StoreItemView({
    super.key,
    required this.item,
    this.more = const [],
    this.onOpenMore,
    this.inCart = false,
    this.buyOff = false,
    this.notify,
    this.onBuy,
    this.onToggleCart,
    this.onPreview,
  });

  /// "Tell me when buying is open", under the "buying is off" line (core/notify_me.dart).
  final Widget? notify;

  /// Other items beside it (the same subject first).
  final List<StoreItem> more;
  final ValueChanged<StoreItem>? onOpenMore;

  final StoreItem item;
  final bool inCart, buyOff;
  final VoidCallback? onBuy, onToggleCart, onPreview;

  /// From this body width the about card and the buy column sit side by side.
  static const double _twoFrom = 760;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final sun = kit.accent(AppAccent.sun);
    final price = item.price;
    final priceBox = Container(
      key: const ValueKey('store.price'),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: sun.tint,
        borderRadius: BorderRadius.circular(AppRadius.cardWide),
        border: Border.all(color: Color.alphaBlend(sun.color.withValues(alpha: .45), sun.tint), width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (!price.isFree) Text(t('شامل الضريبة', 'Including VAT'), style: AppType.meta(context)),
        Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: AppSpace.xs, children: [
          Text(appDigits(price.isFree ? 'sd_no_fee'.tr : storeShortMoney(price.gross, price.currency)),
              style: AppType.display(context).copyWith(color: c.textDark, fontWeight: FontWeight.w800)),
          if (item.pointsPrice != null && !price.isFree)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xxs),
              child: Text(appDigits('sd_or_points'.tr.replaceAll('{n}', '${item.pointsPrice}')), style: AppType.meta(context)),
            ),
        ]),
      ]),
    );
    final buyCard = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        priceBox,
        const SizedBox(height: AppSpace.md),
        _actions(context),
        if (item.previewUrl != null && !item.previewIsImage)
          // a plain link under the buttons (Stu2Store: "افتح المعاينة، ١٢ صفحة")
          InkWell(
            key: const ValueKey('store.item.preview'),
            onTap: onPreview,
            borderRadius: BorderRadius.circular(AppRadius.chip),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Center(
                child: Text(
                    appDigits([t('افتح المعاينة', 'Open the preview'), if ((item.previewPages ?? 0) > 0) storePagesText(item.previewPages!)].join(t('، ', ', '))),
                    style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
      ]),
    );
    final perks = AppCard(
      child: StuRules(tone: sun, items: [
        (icon: Icons.download_outlined, text: 'sd_store_offline'.tr),
        (icon: Icons.sync_rounded, text: 'sd_store_updates'.tr),
        (icon: Icons.lock_outline_rounded, text: 'sd_store_yours'.tr),
      ]),
    );
    final facts = [
      if (item.pages != null && item.pages! > 0) (appDigits('${item.pages}'), t('صفحة', 'pages')),
      if (item.contents.isNotEmpty) (appDigits('${item.contents.length}'), t('أجزاء', 'parts')),
      if (item.fileSize > 0) (storeSizeText(item.fileSize), t('حجم الملف', 'file size')),
    ];
    final about = item.description.trim().isEmpty && facts.isEmpty
        ? null
        : AppCard(
            key: const ValueKey('store.item.about'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(
                header: true,
                child: Text('s7m_item_about_${storeKinds.contains(item.kind) ? item.kind : 'other'}'.tr, style: AppType.section(context)),
              ),
              if (item.description.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpace.sm),
                StoreAbout(item.description),
              ],
              if (facts.isNotEmpty) ...[
                const SizedBox(height: AppSpace.md),
                Row(children: [
                  for (final (i, f) in facts.indexed) ...[
                    if (i > 0) const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.tile),
                          color: kit.well,
                          border: Border.all(color: kit.line, width: AppBorder.strong),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(f.$1, maxLines: 1, style: AppType.figure(context).copyWith(color: c.textDark)),
                          Text(f.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ],
            ]),
          );
    final preview = item.previewUrl != null && item.previewIsImage
        ? AppCard(
            title: t('معاينة', 'Preview'),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              child: AppNetworkImage(url: item.previewUrl!, fit: BoxFit.contain, enableFullscreen: true),
            ),
          )
        : null;
    final contents = item.contents.isEmpty
        ? null
        : AppCard(
            title: 'stu_st_contents'.tr,
            action: onPreview == null ? null : Align(alignment: AlignmentDirectional.centerEnd, child: StuLink('stu_st_preview'.tr, onTap: onPreview)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, x) in item.contents.indexed) ...[
                if (i > 0) const StuDashLine(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                  child: Row(children: [
                    Expanded(
                        child: Text(appDigits('${i + 1}. ${x.title}'), style: AppType.label(context).copyWith(color: c.textDark, fontSize: 14, fontWeight: FontWeight.w700))),
                    if (x.inPreview) ...[
                      const SizedBox(width: AppSpace.xs),
                      AppStatusBadge(label: 'stu_st_in_preview'.tr, tone: AppTone.success, dense: true),
                    ],
                    if (x.page != null) ...[
                      const SizedBox(width: AppSpace.sm),
                      Text(appDigits('${t('ص', 'p.')} ${x.page}'), style: AppType.meta(context)),
                    ],
                  ]),
                ),
              ],
            ]),
          );
    final others = more.isEmpty
        ? null
        : AppCard(
            title: (item.ownerName.isEmpty ? 'stu_st_more' : 'stu_st_more_owner').tr,
            child: LayoutBuilder(builder: (context, box) {
              final cols = box.maxWidth >= 520 ? 4 : 2;
              final w = (box.maxWidth - (cols - 1) * AppSpace.sm) / cols;
              return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                for (final x in more)
                  SizedBox(
                    width: w,
                    child: StuFramed(
                      key: ValueKey('store.more.${x.id}'),
                      onTap: onOpenMore == null ? null : () => onOpenMore!(x),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                        AspectRatio(aspectRatio: 3 / 4, child: StoreBookCover(item: x)),
                        const SizedBox(height: AppSpace.sm),
                        Text(appDigits(x.price.isFree ? 'sd_no_fee'.tr : storeShortMoney(x.price.gross, x.price.currency)),
                            semanticsLabel: '${x.title}, ${storeCardPrice(x)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.bodyStrong(context).copyWith(color: c.textDark, fontWeight: FontWeight.w800)),
                      ]),
                    ),
                  ),
              ]);
            }),
          );
    final body = LayoutBuilder(builder: (context, box) {
      List<Widget> gap(List<Widget?> xs) => [
            for (final (i, x) in xs.whereType<Widget>().indexed) ...[if (i > 0) const SizedBox(height: AppSpace.ml), x],
          ];
      if (box.maxWidth < _twoFrom) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: gap([buyCard, perks, about, contents, preview, others]));
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: gap([about, contents, preview, others]))),
        const SizedBox(width: AppSpace.ml),
        SizedBox(
          width: AppWidth.control,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: gap([buyCard, perks])),
        ),
      ]);
    });
    return LayoutBuilder(builder: (context, box) {
      final side = AppSpace.gutter(box.maxWidth);
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpace.xxl),
        children: [
          AppHeroOverlap(
            hero: StoreItemHero(item: item),
            body: Padding(
              padding: EdgeInsets.symmetric(horizontal: side),
              child: AppWidthBox(width: AppWidth.content, gutters: false, child: body),
            ),
          ),
        ],
      );
    });
  }

  /// Owned / buying off ("الشراء موقف الحين") / Buy now (the forward button) + the cart.
  Widget _actions(BuildContext context) {
    final c = context.colors;
    if (item.owned) {
      return AppBanner(
        icon: Icons.check_circle_rounded,
        text: t('هذا العنصر في مكتبتك. افتحه من «مكتبتي».', 'This item is in your library. Open it from My Library.'),
        color: c.success,
      );
    }
    if (buyOff) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppBanner(
          key: const ValueKey('store.item.off'),
          icon: Icons.warning_amber_rounded,
          text: 's7m_item_off'.tr,
          color: c.warning,
        ),
        ?notify,
        // "Add to my library" (home v2): keep the book on the bookcase until it can be bought
        const SizedBox(height: AppSpace.sm),
        LibrarySaveButton(kind: 'book', id: item.id, expand: true),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppButton.hot(
        key: const ValueKey('store.item.buy'),
        label: item.price.isFree ? 'sd_store_get'.tr : 'sd_store_buy'.tr,
        icon: Icons.bolt_rounded,
        expand: true,
        size: AppButtonSize.lg,
        onPressed: onBuy,
      ),
      const SizedBox(height: AppSpace.sm),
      AppButton.secondary(
        key: const ValueKey('store.item.cart'),
        label: inCart ? 'sd_store_cart_remove'.tr : t('أضفه للسلة', 'Add to cart'),
        icon: inCart ? Icons.remove_rounded : Icons.add_shopping_cart_rounded,
        expand: true,
        size: AppButtonSize.lg,
        onPressed: onToggleCart,
      ),
      // "Add to my library" (home v2): the book stands on the home's bookcase, marked saved, until it is bought
      const SizedBox(height: AppSpace.sm),
      LibrarySaveButton(kind: 'book', id: item.id, expand: true),
    ]);
  }
}

/// The item's hero (Stu2Store `.st-ihero`): the drawn book large on the start side, the kind tag, the title and the
/// pages / size, on the store's hero surface with the carved edge; the body rides up over its bottom.
class StoreItemHero extends StatelessWidget {
  const StoreItemHero({super.key, required this.item});

  final StoreItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final sun = c.kit.accent(AppAccent.sun);
    final comma = AppConfig.lang == 'ar' ? '، ' : ', ';
    final meta = item.ownerName.isNotEmpty
        ? item.ownerName
        : [
            if (item.pages != null && item.pages! > 0) storePagesText(item.pages!),
            if (item.fileSize > 0) storeSizeText(item.fileSize),
          ].join(comma);
    final place = [if (item.subjectName.isNotEmpty) item.subjectName, if (item.gradeName.isNotEmpty) item.gradeName].join(comma);
    Widget glass(String text, {IconData? icon}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
        );
    final coverW = wide ? AppDashSize.courseTile : AppDashSize.avatar * 1.1;
    final side = wide ? AppSpace.lg : AppSpace.md;
    final overlap = AppHeroOverlap.defaultOverlap(context);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: sun.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text(storeKindLabel(item.kind),
              maxLines: 1, style: AppType.label(context).copyWith(color: sun.ink, fontWeight: FontWeight.w700)),
        ),
        if (place.isNotEmpty) glass(place),
      ]),
      const SizedBox(height: AppSpace.xs),
      Semantics(
        header: true,
        child: Text(item.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: (wide ? AppType.display(context) : AppType.headline(context)).copyWith(color: c.onHero)),
      ),
      if (meta.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        Text(appDigits(meta), style: AppType.body(context).copyWith(color: c.onHero.withValues(alpha: .85))),
      ],
      if (wide && item.updatedAt != null) ...[
        const SizedBox(height: AppSpace.sm),
        glass(appDigits('stu_st_updated'.tr.replaceAll('{when}', AppTime.date(item.updatedAt!, pattern: 'MMMM y')))),
      ],
    ]);
    return AppCarvedHead(
      child: AppHeroSurface(
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              side,
              wide ? AppHeroMetrics.padTopWide : AppHeroMetrics.padTopPhone,
              side,
              AppHeroMetrics.padBottom(overlap) + AppCarvedHead.roomOf(context),
            ),
            child: AppWidthBox(
              width: AppWidth.content,
              gutters: false,
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                SizedBox(
                  width: coverW,
                  child: AspectRatio(aspectRatio: 3 / 4, child: StoreBookCover(item: item, showTitle: wide)),
                ),
                SizedBox(width: wide ? AppSpace.xl : AppSpace.md),
                Expanded(child: text),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The description: four lines, then "More".
class StoreAbout extends StatefulWidget {
  const StoreAbout(this.text, {super.key});
  final String text;

  @override
  State<StoreAbout> createState() => _StoreAboutState();
}

class _StoreAboutState extends State<StoreAbout> {
  bool _open = false;
  static const int _lines = 4;

  @override
  Widget build(BuildContext context) {
    final style = AppType.body(context).copyWith(color: context.colors.textMedium, height: 1.8);
    return LayoutBuilder(builder: (context, box) {
      final p = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: _lines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context))
        ..layout(maxWidth: box.maxWidth);
      final long = p.didExceedMaxLines;
      p.dispose();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.text, maxLines: _open ? null : _lines, overflow: _open ? null : TextOverflow.ellipsis, style: style),
        if (long)
          StuLink((_open ? 'stu_st_less' : 'stu_st_all').tr, ink: context.colors.textDark, onTap: () => setState(() => _open = !_open)),
      ]);
    });
  }
}
