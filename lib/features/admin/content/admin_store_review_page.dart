// lib/features/admin/content/admin_store_review_page.dart
//
// The review of what teachers send to the digital store (AdmContent store, reference 043): the queue at the start, the
// opened item beside it with its cover, preview pages, facts, file and the decision. Super admin only, like its routes.
//
//   GET  /api/v1/admin/store/items?status=pending|published&skip=&limit=
//   POST /api/v1/admin/store/items/{id}/review {approve, note?}     a rejected item goes back to its owner as a draft
//
// Optional keys (D:/platform/design-match/need_adm.md): an item's `owner {id, name}`, `submitted_at`, `category_name`,
// `audience`, `preview_pages`, `file_url`, `file_checked`; the list's `totals {pending, published, review_days,
// rejected_month}`. Each is hidden while the server does not send it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart' show currencySymbolFor;
import 'package:flutter_education_app/features/store/manage/store_manage_api.dart';
import 'package:flutter_education_app/features/store/manage/store_manage_pages.dart' show StoreAdminHubPage;
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

import '../adm_kit.dart';

/// An item with the keys [StoreManageItem] does not keep.
class AdmStoreItem {
  AdmStoreItem(this.raw) : item = StoreManageItem.from(raw);

  final Map<String, dynamic> raw;
  final StoreManageItem item;

  String? _s(String key) => raw[key] == null || '${raw[key]}'.trim().isEmpty ? null : '${raw[key]}'.trim();

  String? get owner => raw['owner'] is Map ? '${(raw['owner'] as Map)['name'] ?? ''}'.trim().nullIfEmpty : null;
  String? get category => _s('category_name');
  String? get audience => _s('audience');
  String? get fileUrl => _s('file_url');
  bool get checked => raw['file_checked'] == true;
  List<String> get pages => [for (final p in raw['preview_pages'] as List? ?? const []) if ('$p'.isNotEmpty) '$p'];

  DateTime? get sentAt {
    final d = DateTime.tryParse(_s('submitted_at') ?? item.updatedAt ?? '');
    return d == null || d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second);
  }

  /// "PDF", "EPUB".
  String? get format {
    final n = item.fileName ?? '';
    final i = n.lastIndexOf('.');
    return i <= 0 || i == n.length - 1 ? null : n.substring(i + 1).toUpperCase();
  }

  String get description {
    final ar = AppConfig.lang == 'ar';
    final first = ar ? item.descriptionAr : item.descriptionEn;
    return first.isNotEmpty ? first : (ar ? item.descriptionEn : item.descriptionAr);
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

/// The item's cover: its picture, or its kind and title on a gradient of its own.
class AdmStoreCover extends StatelessWidget {
  const AdmStoreCover({super.key, required this.item, this.width = 150});

  final StoreManageItem item;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (from, to) = AdmBook.colorsOf(context, item.id);
    final url = item.coverUrl;
    return ExcludeSemantics(
      child: Container(
        width: width,
        height: width * 4 / 3,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [from, to]),
          borderRadius: const BorderRadiusDirectional.horizontal(start: Radius.circular(AppSpace.md), end: Radius.circular(AppSpace.xxs + AppSpace.hair))
              .resolve(Directionality.of(context)),
          boxShadow: AppElevation.of(context, 2),
        ),
        child: Stack(fit: StackFit.expand, children: [
          if (url != null)
            AppNetworkImage(url: url, fit: BoxFit.cover)
          else
            Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
                  decoration: BoxDecoration(color: c.onHero.withValues(alpha: .2), borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Text(storeKindLabel(item.kind), style: AppType.meta(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: AppSpace.xxs),
                Flexible(
                  child: Text(item.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.onHero, height: 1.4)),
                ),
              ]),
            ),
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: AppSpace.xs + AppSpace.hair,
            child: ColoredBox(color: Theme.of(context).colorScheme.scrim.withValues(alpha: .2)),
          ),
        ]),
      ),
    );
  }
}

/// One item, opened: what the student will see, the facts, the file and the decision. [onReview] null: nothing to
/// decide (a published item).
class AdmStoreReviewCard extends StatefulWidget {
  const AdmStoreReviewCard({super.key, required this.entry, this.onReview, this.busy = false});

  final AdmStoreItem entry;
  final void Function(bool approve, String? note)? onReview;
  final bool busy;

  @override
  State<AdmStoreReviewCard> createState() => _AdmStoreReviewCardState();
}

class _AdmStoreReviewCardState extends State<AdmStoreReviewCard> {
  /// The preview strip: one page thumbnail with its caption.
  static const double _previewHeight = 136;

  final _note = TextEditingController();
  bool _rejecting = false, _noteMissing = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _reject() {
    if (!_rejecting) return setState(() => _rejecting = true);
    if (_note.text.trim().isEmpty) return setState(() => _noteMissing = true);
    widget.onReview!(false, _note.text.trim());
  }

  Widget _page(BuildContext context, String url) {
    final c = context.colors;
    return Container(
      width: 96,
      height: 128,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
        boxShadow: AppElevation.of(context, 1),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: () => openExternalLink(url), child: AppNetworkImage(url: url, fit: BoxFit.cover)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = widget.entry;
    final it = e.item;
    final price = it.basePrice > 0 ? it.basePrice : it.price.gross;
    final facts = [
      AdmFact(label: 'ad6_st_kind'.tr, value: storeKindLabel(it.kind)),
      if (e.category != null) AdmFact(label: 'ad6_st_category'.tr, value: e.category!),
      if (it.pages != null) AdmFact(label: 'ad6_st_pages'.tr, value: appNumber(it.pages!)),
      if (e.audience != null) AdmFact(label: 'ad6_st_for'.tr, value: e.audience!),
      AdmFact(
        label: 'ad6_st_price'.tr,
        value: price <= 0 ? 'ad6_st_free'.tr : appMoney(price, currencySymbolFor(it.currency), decimals: price.truncateToDouble() == price ? 0 : 2),
      ),
      if (it.pointsPrice != null)
        AdmFact(
          label: 'ad6_st_points'.tr,
          value: countText(it.pointsPrice!, ar1: 'نقطة واحدة', ar2: 'نقطتان', arFew: '{n} نقاط', arMany: '{n} نقطة', en1: '1 point', en: '{n} points'),
        ),
      if (it.status == 'published') AdmFact(label: 'ad6_st_sales'.tr, value: appNumber(it.salesCount)),
    ];
    final words = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Semantics(header: true, child: Text(it.title, style: AppType.section(context))),
      const SizedBox(height: AppSpace.xs),
      Text(
        [?e.owner, if (e.sentAt != null) 'ad6_st_sent'.tr.replaceAll('{ago}', mdAgo(e.sentAt!))].join('، '),
        style: AppType.meta(context),
      ),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.xxs + AppSpace.hair, runSpacing: AppSpace.xxs, children: [
        AppStatusBadge(label: storeStatusLabel(it.status), tone: it.status == 'published' ? AppTone.success : AppTone.warning, dense: true),
        _previewTag(it),
      ]),
      if (e.description.isNotEmpty) ...[const SizedBox(height: AppSpace.xs), Text(e.description, style: AppType.row(context))],
    ]);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < AppWidth.strip) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [AdmStoreCover(item: it, width: 120), AppSpace.gapMd, words]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AdmStoreCover(item: it),
            const SizedBox(width: AdmSplit.gap),
            Expanded(child: words),
          ]);
        }),
        if (e.pages.isNotEmpty) ...[
          AppSpace.gapMd,
          AdmSecHeading(title: 'ad6_st_preview'.tr, note: 'ad6_st_preview_note'.tr),
          AppSpace.gapSm,
          SizedBox(
            height: _previewHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: e.pages.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpace.xs + AppSpace.hair),
              itemBuilder: (context, i) => Align(alignment: Alignment.topCenter, child: _page(context, e.pages[i])),
            ),
          ),
        ],
        AppSpace.gapMd,
        AdmFactGrid(columns: 3, facts: facts),
        if (it.hasFile) ...[
          AppSpace.gapXs,
          AdmListLine(
            icon: Icons.description_outlined,
            tone: c.kit.error,
            title: it.fileName ?? 'ad6_st_file'.tr,
            line: [if (it.fileSize > 0) appDigits(storeSizeLabel(it.fileSize)), if (e.checked) 'ad6_st_checked'.tr].join('، '),
            last: true,
            trailing: e.fileUrl == null
                ? null
                : AppButton.secondary(label: 'ad6_st_open'.tr, icon: Icons.open_in_new_rounded, size: AppButtonSize.sm, onPressed: () => openExternalLink(e.fileUrl)),
          ),
        ],
        if (widget.onReview != null) ...[
          AppSpace.gapSm,
          AdmDecision(children: [
            if (_rejecting)
              AppField(
                key: const ValueKey('store.review.note'),
                controller: _note,
                label: 'ad6_st_reason'.tr,
                maxLines: 3,
                errorText: _noteMissing ? 'ad6_st_reason_needed'.tr : null,
                onChanged: (_) => _noteMissing ? setState(() => _noteMissing = false) : null,
              ),
            Row(children: [
              Expanded(
                child: AppButton.primary(
                  key: const ValueKey('store.review.approve'),
                  label: 'ad6_st_approve'.tr,
                  icon: Icons.check_rounded,
                  expand: true,
                  busy: widget.busy,
                  onPressed: widget.busy ? null : () => widget.onReview!(true, null),
                ),
              ),
              AppSpace.gapXs,
              AppButton.danger(
                key: const ValueKey('store.review.reject'),
                label: (_rejecting ? 'ad6_st_reject_send' : 'ad6_st_reject').tr,
                icon: Icons.close_rounded,
                dangerOutline: true,
                onPressed: widget.busy ? null : _reject,
              ),
            ]),
          ]),
        ],
      ]),
    );
  }
}

Widget _previewTag(StoreManageItem it) => AppStatusBadge(
      label: (it.hasPreview ? 'ad6_st_has_preview' : 'ad6_st_no_preview').tr,
      tone: it.hasPreview ? AppTone.success : AppTone.warning,
      dense: true,
    );

class AdminStoreReviewPage extends StatefulWidget {
  const AdminStoreReviewPage({super.key});

  @override
  State<AdminStoreReviewPage> createState() => _AdminStoreReviewPageState();
}

class _AdminStoreReviewPageState extends State<AdminStoreReviewPage> {
  static const _statuses = ['pending', 'published'];

  int _tab = 0;
  final Map<String, List<AdmStoreItem>> _rows = {};
  final Map<String, int> _total = {};
  Map _totals = const {};
  String? _error;
  int? _openId, _busy;
  bool _more = false;

  String get _status => _statuses[_tab];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() => Future.wait([for (final s in _statuses) _load(s)]);

  Future<void> _load(String status, {bool more = false}) async {
    final have = more ? _rows[status] ?? const <AdmStoreItem>[] : const <AdmStoreItem>[];
    try {
      final r = await ApiClient.instance.get('$kStoreAdminPath/items', queryParams: {'status': status, 'skip': have.length, 'limit': 50});
      if (!mounted || r is! Map) return;
      setState(() {
        _error = null;
        _rows[status] = [...have, for (final x in r['items'] as List? ?? const []) if (x is Map) AdmStoreItem(Map<String, dynamic>.from(x))];
        _total[status] = (r['total'] as num?)?.toInt() ?? _rows[status]!.length;
        if (r['totals'] is Map) _totals = r['totals'] as Map;
      });
    } catch (e) {
      if (mounted) setState(() => _error = storeErrorText(ApiException.from(e).code) ?? ApiException.from(e).message);
    }
  }

  Future<void> _loadMore() async {
    setState(() => _more = true);
    await _load(_status, more: true);
    if (mounted) setState(() => _more = false);
  }

  Future<void> _review(AdmStoreItem e, bool approve, String? note, {BuildContext? page}) async {
    if (approve && !await appConfirm(context, message: 'ad6_st_approve_q'.tr.replaceAll('{title}', e.item.title), confirmLabel: 'ad6_st_approve'.tr)) return;
    setState(() => _busy = e.item.id);
    final r = await const StoreManageApi().review(e.item.id, approve: approve, note: note);
    if (!mounted) return;
    setState(() => _busy = null);
    if (r == null) return;
    if (page != null && page.mounted) Navigator.of(page).pop();
    await _loadAll();
  }

  Widget _card(AdmStoreItem e, {BuildContext? page}) => AdmStoreReviewCard(
        key: ValueKey('store.review.${e.item.id}'),
        entry: e,
        busy: _busy == e.item.id,
        onReview: e.item.status == 'pending' ? (ok, note) => _review(e, ok, note, page: page) : null,
      );

  String _headline() {
    final n = _total['pending'];
    if (n == null) return 'ad6_st_title'.tr;
    return countText(n,
        ar0: 'لا عناصر تنتظر المراجعة',
        ar1: 'عنصر واحد من المعلمين ينتظر النشر',
        ar2: 'عنصران من المعلمين ينتظران النشر',
        arFew: '{n} عناصر من المعلمين تنتظر النشر',
        arMany: '{n} عنصرًا من المعلمين ينتظر النشر',
        en0: 'Nothing waits for review',
        en1: "1 teacher's item waits to be published",
        en: "{n} teachers' items wait to be published");
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows[_status];
    final open = rows == null || rows.isEmpty ? null : rows.firstWhere((e) => e.item.id == _openId, orElse: () => rows.first);
    final pending = _total['pending'], published = _total['published'];
    return AdmPage(
      width: AppWidth.full,
      ride: true,
      pageKey: const ValueKey(kAdminStoreFeatureKey),
      helpPageId: 'admin.store',
      title: 'ad6_st_title'.tr,
      kicker: 'ad6_st_title'.tr,
      headline: _headline(),
      subtitle: 'ad6_st_line'.tr,
      onRefresh: _loadAll,
      stats: [
        if (pending != null) AppHeroStat(value: appNumber(pending), label: 'ad6_st_waiting'.tr),
        if (published != null) AppHeroStat(value: appNumber(published), label: 'ad6_st_published'.tr),
        if (_totals['review_days'] is num)
          AppHeroStat(value: appNumber(_totals['review_days'] as num, decimals: 1), label: 'ad6_st_days'.tr),
        if (_totals['rejected_month'] is num) AppHeroStat(value: appNumber(_totals['rejected_month'] as num), label: 'ad6_st_rejected'.tr),
      ],
      actions: [
        AdmTableMenu(onHero: true, items: [
          AdmMenuItem(
            icon: Icons.receipt_long_outlined,
            label: 'ad6_st_orders'.tr,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StoreAdminHubPage(superAdmin: true))),
          ),
        ]),
      ],
      body: AdmSplit(
        listWidth: AppWidth.control - AppSpace.ml,
        pane: open == null ? null : _card(open),
        children: (context, split) => [
          AdmListCard(children: [
            AppTabs(
              expand: true,
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
              items: [
                AppTabItem('${'ad6_st_waiting'.tr}${(pending ?? 0) > 0 ? ' ${appNumber(pending!)}' : ''}'),
                AppTabItem('ad6_st_published_tab'.tr),
              ],
            ),
            if (_error != null && rows == null)
              AppErrorState(message: _error, onRetry: _loadAll)
            else if (rows == null)
              const AppListSkeleton(items: 3, padding: EdgeInsets.zero)
            else if (rows.isEmpty)
              AppEmpty(icon: Icons.storefront_outlined, title: (_tab == 0 ? 'ad6_st_none' : 'ad6_st_none_pub').tr)
            else
              for (final e in rows)
                AdmPickRow(
                  key: ValueKey('store.review.row.${e.item.id}'),
                  leading: AdmBook(seed: e.item.id, url: e.item.coverUrl, height: AppTouch.min),
                  title: e.item.title,
                  line: [?e.owner, [storeKindLabel(e.item.kind), ?e.format].join(' ')].join('، '),
                  end: _previewTag(e.item),
                  selected: split && identical(e, open),
                  onTap: split
                      ? () => setState(() => _openId = e.item.id)
                      : () => admPushPane<void>(context, title: e.item.title, builder: (page) => _card(e, page: page)),
                ),
            if (rows != null && rows.length < (_total[_status] ?? 0))
              Center(child: AppButton.ghost(label: 'ad6_more_rows'.tr, busy: _more, onPressed: _more ? null : _loadMore)),
          ]),
        ],
      ),
    );
  }
}
