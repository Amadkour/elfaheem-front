// lib/features/store/store_widgets.dart — the store's small shared pieces (D-1333): kind names and glyphs, the cover
// (a picture, else the course book cover), the price block (net / VAT / gross with the currency, the points price)
// and the browse card. Plain values only.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_list_card.dart' show CourseCoverArt, courseSubjectKeyOf;
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency, AppCurrencyX;
import 'package:flutter_education_app/features/store/store_models.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

String storeKindLabel(String kind) => switch (kind) {
      'ebook' => t('كتاب', 'Book'),
      'summary' => t('ملخص', 'Summary'),
      'notes' => t('مذكرة', 'Notes'),
      _ => t('ملف', 'File'),
    };

IconData storeKindIcon(String kind) => switch (kind) {
      'ebook' => Icons.menu_book_rounded,
      'summary' => Icons.summarize_rounded,
      'notes' => Icons.sticky_note_2_rounded,
      _ => Icons.description_rounded,
    };

String storePagesText(int pages) => countText(pages, ar1: 'صفحة واحدة', ar2: 'صفحتان', arFew: '{n} صفحات', arMany: '{n} صفحة', en1: '1 page', en: '{n} pages');

/// "2.4 MB".
String storeSizeText(int bytes) {
  if (bytes <= 0) return '';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// An item's cover: its picture, else the book cover the courses use (tone from the title).
class StoreCover extends StatelessWidget {
  const StoreCover({super.key, required this.id, required this.title, this.url = '', this.width, this.height});

  final int id;
  final String title, url;
  final double? width, height;

  @override
  Widget build(BuildContext context) {
    final art = CourseCoverArt(seed: id, label: title, toneKey: title, width: width, height: height);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: AppRadius.cardAll,
        child: url.isEmpty ? art : AppNetworkImage(url: url, width: width, height: height),
      ),
    );
  }
}

/// The price of an item: the gross large, then net · VAT (percent) with the currency, and the points price.
class StorePriceBlock extends StatelessWidget {
  const StorePriceBlock({super.key, required this.price, this.pointsPrice, this.compact = false});

  final StorePrice price;
  final int? pointsPrice;

  /// One line (the browse card).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = price;
    if (compact) {
      return Text(
        p.isFree ? 'sd_no_fee'.tr : storeMoney(p.gross, p.currency),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppType.bodyStrong(context).copyWith(color: c.primary),
      );
    }
    final lines = <(String, String)>[
      (t('السعر قبل الضريبة', 'Price before VAT'), storeMoney(p.net, p.currency)),
      (
        p.vat <= 0 && p.vatPercent <= 0 ? t('ضريبة القيمة المضافة', 'VAT') : '${t('ضريبة القيمة المضافة', 'VAT')} (${p.vatPercentText})',
        p.vat <= 0 && p.vatPercent <= 0 ? t('معفى', 'Exempt') : storeMoney(p.vat, p.currency),
      ),
    ];
    return Column(
      key: const ValueKey('store.price'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(p.isFree ? 'sd_no_fee'.tr : storeMoney(p.gross, p.currency),
            style: AppType.figureLarge(context).copyWith(color: c.textDark)),
        if (!p.isFree) ...[
          Text(t('الإجمالي شامل الضريبة', 'Total including VAT'), style: AppType.meta(context)),
          const SizedBox(height: AppSpace.xs),
          for (final (label, value) in lines)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(label, style: AppType.meta(context))),
                const SizedBox(width: AppSpace.sm),
                Text(value, style: AppType.row(context)),
              ]),
            ),
        ],
        if (pointsPrice != null) ...[
          const SizedBox(height: AppSpace.xs),
          Row(children: [
            Icon(Icons.stars_rounded, size: AppIconSize.sm, color: c.primary),
            const SizedBox(width: AppSpace.xxs),
            Flexible(
              child: Text(t('أو $pointsPrice نقطة', 'or $pointsPrice points'),
                  style: AppType.row(context).copyWith(color: c.primary, fontWeight: FontWeight.w600)),
            ),
          ]),
        ],
      ],
    );
  }
}

/// The accent of an item's drawn cover: the same item keeps its colour on every screen.
AppAccent storeAccentOf(StoreItem item) => AppAccent.values[item.id.abs() % AppAccent.values.length];

/// The colour of an item's drawn cover and the ink on it (Stu2Store): the subject its title names (the course
/// covers' colours, "ملخص الرياضيات" → maths), else the item's own accent.
({Color color, Color fg}) storeCoverColors(BuildContext context, StoreItem item) {
  final c = context.colors;
  final key = courseSubjectKeyOf(item.titleAr.trim().isNotEmpty ? item.titleAr : item.titleEn);
  if (key != 'other') {
    final s = c.kit.subject(key);
    return (color: s.tone.color, fg: s.fg);
  }
  final tone = c.kit.accent(storeAccentOf(item)).color;
  return (color: tone, fg: ThemeData.estimateBrightnessForColor(tone) == Brightness.dark ? c.onHero : c.kit.ink);
}

/// "45 ر.س" / "SAR 45" (whole amounts without decimals; the currency is the server's): the card's price.
String storeShortMoney(double amount, String currency) {
  final code = currency.trim().toUpperCase();
  final known = AppCurrency.values.where((x) => x.code == code);
  if (known.isNotEmpty) return coursePriceLabel(known.first, amount);
  final n = amount.toStringAsFixed(amount == amount.truncateToDouble() ? 0 : 2);
  return appDigits(code.isEmpty ? n : (AppConfig.lang == 'ar' ? '$n $code' : '$code $n'));
}

/// The words on a cover: the title up to its first comma or colon ("ملخص الرياضيات ٢ ث، الفصل الأول" → its first part).
String storeCoverTitle(String title) {
  final cut = title.split(RegExp('[،,:]')).first.trim();
  return cut.isEmpty ? title : cut;
}

/// A drawn book (Stu2Store `.st-cv`): the subject's colour under a light-to-dark wash, the spine on the binding edge,
/// the pages' edge peeking out on the other side, a soft disc in the closing corner, the kind as a glass tag at the
/// top and the title at the bottom. With a picture ([StoreItem.coverUrl]) the picture is drawn in the same frame.
class StoreBookCover extends StatelessWidget {
  const StoreBookCover({super.key, required this.item, this.showTitle = true, this.mini = false});

  final StoreItem item;
  final bool showTitle;

  /// A small cover in a row (the checkout lines, My Library): no tag, no title, tighter corners.
  final bool mini;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final colors = storeCoverColors(context, item);
    final spineR = Radius.circular(mini ? AppRadius.chip : AppRadius.nav);
    final pageR = Radius.circular(mini ? AppBorder.line : AppSpace.xxs);
    final radius = BorderRadiusDirectional.only(topStart: spineR, bottomStart: spineR, topEnd: pageR, bottomEnd: pageR);
    final tag = Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppBorder.focus),
      decoration: BoxDecoration(color: c.onHero.withValues(alpha: .24), borderRadius: AppRadius.chipAll),
      child: Text(storeKindLabel(item.kind),
          maxLines: 1, style: AppType.overline(context).copyWith(color: colors.fg, fontWeight: FontWeight.w700)),
    );
    final Widget face = item.coverUrl.isNotEmpty
        ? Stack(fit: StackFit.expand, children: [
            AppNetworkImage(url: item.coverUrl),
            if (!mini) PositionedDirectional(top: AppSpace.sm, start: AppSpace.md, child: tag),
          ])
        : LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth.isFinite ? box.maxWidth : AppDashSize.courseTile;
            final disc = w * .62;
            return DecoratedBox(
              decoration: BoxDecoration(color: colors.color),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topEnd.resolve(Directionality.of(context)),
                    end: AlignmentDirectional.bottomStart.resolve(Directionality.of(context)),
                    colors: [c.onHero.withValues(alpha: .18), c.kit.deep.withValues(alpha: .22)],
                  ),
                ),
                child: Stack(fit: StackFit.expand, children: [
                  PositionedDirectional(
                    end: -w * .18,
                    bottom: -disc * .36,
                    width: disc,
                    height: disc,
                    child: DecoratedBox(
                      decoration: BoxDecoration(shape: BoxShape.circle, color: c.onHero.withValues(alpha: .16)),
                    ),
                  ),
                  // the spine on the binding edge
                  PositionedDirectional(
                    top: 0,
                    bottom: 0,
                    start: 0,
                    width: mini ? AppSpace.xxs : AppSpace.xs,
                    child: ColoredBox(color: c.kit.deep.withValues(alpha: .18)),
                  ),
                  if (!mini) PositionedDirectional(top: AppSpace.sm, start: AppSpace.md, child: tag),
                  if (showTitle && !mini)
                    PositionedDirectional(
                      start: AppSpace.md,
                      end: AppSpace.sm,
                      bottom: AppSpace.sm,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(storeCoverTitle(item.title),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.tileTitle(context).copyWith(color: colors.fg, fontWeight: FontWeight.w800)),
                        if (item.ownerName.isNotEmpty)
                          Text(item.ownerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.overline(context).copyWith(color: colors.fg, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                ]),
              ),
            );
          });
    final edge = mini ? AppBorder.focus : AppBorder.focus * 1.5;
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            // the pages' edge on the open side
            BoxShadow(color: c.kit.warmTone.tint, offset: Offset(rtl ? -edge : edge, edge)),
            if (!mini) ...AppElevation.of(context, 2),
          ],
        ),
        child: ClipRRect(borderRadius: radius, child: face),
      ),
    );
  }
}

/// "45 ريال أو 450 نقطة" (no "free" as a selling point: a free item says "بدون رسوم").
String storeCardPrice(StoreItem item) {
  final p = item.price;
  final money = p.isFree ? 'sd_no_fee'.tr : storeMoney(p.gross, p.currency);
  return item.pointsPrice == null || p.isFree ? money : '$money ${'sd_or_points'.tr.replaceAll('{n}', '${item.pointsPrice}')}';
}

/// A browse card (Stu2Store `.st-it`): the drawn book, the title, the pages, then the price (large) with the points
/// price beside it, and on the end "عندك" / "في السلة" / the round add button.
class StoreItemCard extends StatelessWidget {
  const StoreItemCard({super.key, required this.item, this.inCart = false, this.onTap, this.onAdd});

  final StoreItem item;
  final bool inCart;
  final VoidCallback? onTap;

  /// Puts the item in the cart; null hides the button.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = item.price;
    final price = storeCardPrice(item);
    final money = p.isFree ? 'sd_no_fee'.tr : storeShortMoney(p.gross, p.currency);
    final points = item.pointsPrice == null || p.isFree ? null : 'sd_or_points'.tr.replaceAll('{n}', '${item.pointsPrice}');
    final Widget? foot = item.owned
        ? AppStatusBadge(label: 's7m_store_owned'.tr, icon: Icons.check_rounded, tone: AppTone.success, dense: true)
        : inCart
            ? AppStatusBadge(label: t('في السلة', 'In cart'), tone: AppTone.warning, dense: true)
            : onAdd == null
                ? null
                : AppPop(
                    child: Semantics(
                      button: true,
                      label: 'sd_store_add'.tr,
                      child: AppJelly(
                        child: Material(
                          key: ValueKey('store.add.${item.id}'),
                          type: MaterialType.transparency,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onAdd,
                            child: SizedBox.square(
                              dimension: AppTouch.min,
                              child: Center(
                                child: Container(
                                  width: AppIconSize.xl + AppSpace.xxs / 2,
                                  height: AppIconSize.xl + AppSpace.xxs / 2,
                                  decoration: BoxDecoration(
                                    color: c.kit.accent(AppAccent.sun).color,
                                    shape: BoxShape.circle,
                                    boxShadow: AppElevation.of(context, 1),
                                  ),
                                  child: Icon(Icons.add_rounded, color: c.kit.ink, size: AppIconSize.sm),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
    return Semantics(
      button: true,
      label: '${item.title}, $price',
      child: StuFramed(
        key: ValueKey('store.card.${item.id}'),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(aspectRatio: 3 / 4, child: StoreBookCover(item: item)),
            const SizedBox(height: AppSpace.sm),
            ExcludeSemantics(
              child: Text(item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.tileTitle(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            ),
            if (item.ownerName.isNotEmpty)
              ExcludeSemantics(child: Text(item.ownerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
            if (item.pages != null && item.pages! > 0)
              ExcludeSemantics(
                child: Text(appDigits(storePagesText(item.pages!)), maxLines: 1, style: AppType.meta(context)),
              ),
            const Spacer(),
            const SizedBox(height: AppSpace.xxs),
            ExcludeSemantics(
              // the price and the points on one line where they fit; the tag / add button after them, on the end,
              // or on its own line on a narrow card (the design's flex-wrap)
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xxs,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: AppSpace.xs,
                    children: [
                      Text(appDigits(money),
                          maxLines: 1,
                          style: AppType.figure(context).copyWith(color: c.textDark, fontWeight: FontWeight.w800)),
                      if (points != null) Text(appDigits(points), maxLines: 1, style: AppType.meta(context)),
                    ],
                  ),
                  ?foot,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
