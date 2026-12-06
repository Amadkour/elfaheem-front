// lib/features/store/manage/store_manage_views.dart
//
// The digital store's management widgets from plain values (D-1336): no request, no provider, so the layout harness
// pumps each one at 320 and 1400 px in both languages.
//
//   StoreItemStatusBadge   draft / pending / published / hidden as a tinted pill
//   StoreItemCard          cover, title, kind · price, file state, status
//   StoreItemsListBody     the status filter chips + the cards (+ "New item")
//   StoreItemForm          the create / edit form (titles, description, kind, category, country, stage / grade /
//                          subject, price, points, VAT exempt, cover, file + preview upload with progress, publish)
//   StoreReviewQueueBody   the super admin's pending items with Approve / Reject
//   StoreRejectSheet       the reason of a rejection
//   StoreOrdersBody        the super admin's orders table (cards on phones) with the status filter and Export
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart' show currencySymbolFor;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/edu_pickers.dart';

import '../../admin/admin_common.dart' show t, money, shortDateTime;
import '../../admin/sup/sup_parts_e.dart' show SupNote, supGridOf;
import 'store_manage_api.dart';

AppTone storeStatusTone(String status) => switch (status) {
      'published' => AppTone.success,
      'pending' => AppTone.warning,
      'hidden' => AppTone.neutral,
      _ => AppTone.info,
    };

AppTone storeOrderTone(String status) => switch (status) {
      'paid' => AppTone.success,
      'pending' => AppTone.warning,
      'failed' => AppTone.danger,
      _ => AppTone.neutral,
    };

/// "120 EGP" (the price as entered) and the points price when set.
String storePriceLine(StoreManageItem it) {
  final cash = it.basePrice <= 0 ? t('مجاني', 'Free') : money(it.basePrice, currencySymbolFor(it.currency));
  return appDigits(it.pointsPrice == null ? cash : '$cash · ${t('${it.pointsPrice} نقطة', '${it.pointsPrice} points')}');
}

class StoreItemStatusBadge extends StatelessWidget {
  const StoreItemStatusBadge({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) => AppStatusBadge(label: storeStatusLabel(status), tone: storeStatusTone(status), dense: true);
}

/// The cover in the editor (Tea2Money store): the image, or a gradient with the title; Change cover under it.
class StoreCoverPreview extends StatelessWidget {
  const StoreCoverPreview({super.key, this.url, required this.title, this.busy = false, this.onPick, this.onRemove});
  final String? url;
  final String title;
  final bool busy;
  final VoidCallback? onPick, onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final has = url != null && url!.isNotEmpty;
    final face = ClipRRect(
      borderRadius: AppRadius.chipAll,
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: has
            ? Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: c.inputBg))
            : DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [set.a, c.kit.deep]),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.sm),
                  child: Align(
                    alignment: AlignmentDirectional.bottomStart,
                    child: Text(title,
                        maxLines: 4, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
      ),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      face,
      AppSpace.gapXs,
      AppButton.secondary(
        key: const ValueKey('store.cover'),
        label: has ? t('تغيير الغلاف', 'Change cover') : t('اختر صورة', 'Choose image'),
        icon: Icons.image_rounded,
        busy: busy,
        size: AppButtonSize.sm,
        onPressed: onPick,
      ),
      if (onRemove != null) AppButton.ghost(label: t('إزالة', 'Remove'), size: AppButtonSize.sm, onPressed: onRemove),
    ]);
  }
}

/// The cover thumbnail (a drawn placeholder without one).
class StoreCoverThumb extends StatelessWidget {
  const StoreCoverThumb({super.key, this.url, this.width = 56});
  final String? url;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final placeholder = ColoredBox(
      color: c.inputBg,
      child: Center(child: Icon(Icons.menu_book_rounded, color: c.textLight, size: AppIconSize.lg)),
    );
    return ClipRRect(
      borderRadius: AppRadius.chipAll,
      child: SizedBox(
        width: width,
        height: width * 4 / 3,
        child: (url == null || url!.isEmpty)
            ? placeholder
            : Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, _, _) => placeholder),
      ),
    );
  }
}

class StoreItemCard extends StatelessWidget {
  const StoreItemCard({super.key, required this.item, this.selected = false, this.onTap, this.trailing});
  final StoreManageItem item;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final meta = [
      storeKindLabel(item.kind),
      storePriceLine(item),
      if (item.salesCount > 0) t('${item.salesCount} مبيعات', '${item.salesCount} sales'),
    ].map(appDigits).join(' · ');
    return AppCard(
      highlight: selected,
      onTap: onTap,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        StoreCoverThumb(url: item.coverUrl),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.title, style: AppType.row(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: AppSpace.xxs),
            Text(meta, style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            AppSpace.gapXs,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              StoreItemStatusBadge(status: item.status),
              if (!item.hasFile)
                AppStatusBadge(label: t('بلا ملف', 'No file'), tone: AppTone.danger, dense: true)
              else if (item.fileName != null)
                Text(storeSizeLabel(item.fileSize), style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ]),
        ),
        ?trailing,
      ]),
    );
  }
}

/// The list side: status chips with counts, then the cards.
class StoreItemsListBody extends StatelessWidget {
  const StoreItemsListBody({
    super.key,
    required this.items,
    required this.status,
    required this.onStatus,
    required this.onOpen,
    required this.onNew,
    this.selectedId,
    this.loading = false,
  });

  final List<StoreManageItem> items;
  final String? status;
  final ValueChanged<String?> onStatus;
  final ValueChanged<StoreManageItem> onOpen;
  final VoidCallback onNew;
  final int? selectedId;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final shown = status == null ? items : [for (final i in items) if (i.status == status) i];
    int count(String s) => items.where((i) => i.status == s).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        EduChoiceChip(label: appDigits('${t('الكل', 'All')} (${items.length})'), selected: status == null, onTap: () => onStatus(null)),
        for (final s in kStoreStatuses) EduChoiceChip(label: appDigits('${storeStatusLabel(s)} (${count(s)})'), selected: status == s, onTap: () => onStatus(s)),
      ]),
      AppSpace.gapMd,
      if (loading)
        const AppListSkeleton(items: 4)
      else if (shown.isEmpty)
        AppEmpty(
          icon: Icons.menu_book_rounded,
          title: items.isEmpty ? t('لا عناصر بعد', 'No items yet') : t('لا عناصر بهذه الحالة', 'No items with this status'),
          message: items.isEmpty ? t('أضف كتاباً أو ملخصاً ليبيعه المتجر.', 'Add a book or a summary for the store to sell.') : null,
          actionLabel: items.isEmpty ? t('عنصر جديد', 'New item') : null,
          onAction: items.isEmpty ? onNew : null,
        )
      else
        for (final it in shown) ...[
          StoreItemCard(item: it, selected: it.id == selectedId, onTap: () => onOpen(it)),
          AppSpace.gapXs,
        ],
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  The form
// ═════════════════════════════════════════════════════════════════════════════

/// The values of the form, as the server takes them.
class StoreItemDraft {
  StoreItemDraft.from(StoreManageItem? it, {String? country})
      : titleAr = TextEditingController(text: it?.titleAr ?? ''),
        titleEn = TextEditingController(text: it?.titleEn ?? ''),
        descAr = TextEditingController(text: it?.descriptionAr ?? ''),
        descEn = TextEditingController(text: it?.descriptionEn ?? ''),
        price = TextEditingController(text: it == null ? '' : _num(it.basePrice)),
        points = TextEditingController(text: it?.pointsPrice?.toString() ?? ''),
        pages = TextEditingController(text: it?.pages?.toString() ?? ''),
        kind = it?.kind ?? 'ebook',
        country = it?.countryCode ?? country,
        stageId = it?.stageId,
        gradeId = it?.gradeId,
        subjectId = it?.subjectId,
        categoryId = it?.categoryId,
        vatExempt = it?.vatExempt ?? false,
        coverUrl = it?.coverUrl,
        _initialCover = it?.coverUrl;

  static String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  final TextEditingController titleAr, titleEn, descAr, descEn, price, points, pages;
  String kind;
  String? country;
  int? stageId, gradeId, subjectId, categoryId;
  bool vatExempt;
  String? coverUrl;
  final String? _initialCover;

  bool get hasTitle => titleAr.text.trim().isNotEmpty || titleEn.text.trim().isNotEmpty;
  double? get priceValue => double.tryParse(price.text.trim().replaceAll(',', '.'));
  bool get valid => hasTitle && priceValue != null && priceValue! >= 0;

  /// The body of POST / PATCH. Every field is sent (null clears an optional one), except the cover: it is set by its
  /// own upload route, so the body only clears it (D-1339).
  Map<String, dynamic> body() => {
        'title_ar': titleAr.text.trim(),
        'title_en': titleEn.text.trim(),
        'description_ar': descAr.text.trim(),
        'description_en': descEn.text.trim(),
        'kind': kind,
        'price': priceValue ?? 0,
        'points_price': int.tryParse(points.text.trim()),
        'pages': int.tryParse(pages.text.trim()),
        'vat_exempt': vatExempt,
        'country_code': country,
        'stage_id': stageId,
        'grade_id': gradeId,
        'subject_id': subjectId,
        'category_id': categoryId,
        if (_initialCover != null && coverUrl == null) 'cover_url': null,
      };

  void dispose() {
    for (final c in [titleAr, titleEn, descAr, descEn, price, points, pages]) {
      c.dispose();
    }
  }
}

/// What the form asks its host to do.
abstract class StoreFormActions {
  /// Another country: the host loads that country's stages / subjects.
  void country(String code);

  /// Save the [body]; the host creates the item when it is new.
  Future<void> save(Map<String, dynamic> body);

  /// Pick + crop + upload the cover of the saved item; the new URL or null.
  Future<String?> pickCover();

  /// Pick + upload the item file (`file`) or its preview (`preview`).
  void upload(String kind);
  void publish();
  void hide();
  void delete();
}

class StoreItemForm extends StatefulWidget {
  const StoreItemForm({
    super.key,
    required this.item,
    required this.actions,
    this.countries = const {},
    this.country,
    this.stages = const [],
    this.subjects = const [],
    this.categories = const [],
    this.saving = false,
    this.uploading = const {},
  });

  /// Null = a new item.
  final StoreManageItem? item;
  final StoreFormActions actions;

  /// code → name.
  final Map<String, String> countries;
  final String? country;
  final List<EduStage> stages;
  final List<EduSubject> subjects;
  final List<StoreChoice<int>> categories;
  final bool saving;

  /// `file` / `preview` → the upload's progress (0..1) while it runs.
  final Map<String, double> uploading;

  @override
  State<StoreItemForm> createState() => _StoreItemFormState();
}

class _StoreItemFormState extends State<StoreItemForm> {
  late StoreItemDraft _d = StoreItemDraft.from(widget.item, country: widget.country);
  bool _coverBusy = false;

  @override
  void didUpdateWidget(StoreItemForm old) {
    super.didUpdateWidget(old);
    // another item opened, or the server answered a save: start from its values again (an upload keeps the edits)
    if (old.item?.id != widget.item?.id || (old.saving && !widget.saving && old.item?.updatedAt != widget.item?.updatedAt)) {
      final keep = _d;
      _d = StoreItemDraft.from(widget.item, country: widget.country);
      WidgetsBinding.instance.addPostFrameCallback((_) => keep.dispose());
    }
  }

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  void _set(VoidCallback fn) => setState(fn);

  Future<void> _cover() async {
    // a new item is saved first: the cover route needs its id (D-1339)
    if (widget.item == null) {
      if (!_d.valid) {
        showAppNotice(t('اكتب العنوان والسعر أولاً، ثم أضف الغلاف', 'Enter the title and the price first, then add the cover'), error: true);
        return;
      }
      setState(() => _coverBusy = true);
      await widget.actions.save(_d.body());
      if (!mounted) return;
      if (widget.item == null) {
        setState(() => _coverBusy = false);
        return;
      }
    }
    setState(() => _coverBusy = true);
    final url = await widget.actions.pickCover();
    if (!mounted) return;
    setState(() {
      _coverBusy = false;
      if (url != null) _d.coverUrl = url;
    });
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final c = context.colors;
    final subjects = () {
      if (_d.gradeId == null) return widget.subjects;
      for (final s in widget.stages) {
        for (final g in s.grades) {
          if (g.id == _d.gradeId && g.subjectIds.isNotEmpty) {
            final ids = g.subjectIds.toSet();
            return [for (final x in widget.subjects) if (ids.contains(x.id)) x];
          }
        }
      }
      return widget.subjects;
    }();
    final digits = [FilteringTextInputFormatter.digitsOnly];
    final moneyChars = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      // ── head: title + status ──
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(it == null ? t('عنصر جديد', 'New item') : it.title, style: AppType.section(context), maxLines: 2, overflow: TextOverflow.ellipsis)),
        if (it != null) ...[AppSpace.gapXs, StoreItemStatusBadge(status: it.status)],
      ]),
      if (it?.status == 'pending') ...[
        AppSpace.gapXs,
        Text(t('ينتظر موافقة الإدارة قبل أن يظهر في المتجر.', 'Waiting for the admins to approve it before it shows in the store.'), style: AppType.meta(context)),
      ],
      AppSpace.gapMd,

      // ── Tea2Money store: the titles beside the cover, the descriptions, then type · price · points ──
      LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 560;
        Widget cols(List<Widget> kids) => wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (var i = 0; i < kids.length; i++) ...[if (i > 0) AppSpace.gapSm, Expanded(child: kids[i])],
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < kids.length; i++) ...[if (i > 0) AppSpace.gapSm, kids[i]],
              ]);
        final titles = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppField(controller: _d.titleAr, label: t('العنوان بالعربي', 'Title (Arabic)'), maxLength: 200, onChanged: (_) => _set(() {})),
          AppSpace.gapSm,
          AppField(controller: _d.titleEn, label: t('العنوان بالإنجليزي', 'Title (English)'), ltr: true, maxLength: 200, onChanged: (_) => _set(() {})),
        ]);
        final cover = StoreCoverPreview(
          url: _d.coverUrl,
          title: _d.titleAr.text.trim().isEmpty ? (it?.title ?? '') : _d.titleAr.text.trim(),
          busy: _coverBusy,
          onPick: _coverBusy ? null : _cover,
          onRemove: _d.coverUrl == null ? null : () => _set(() => _d.coverUrl = null),
        );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: titles),
              AppSpace.gapMd,
              SizedBox(width: AppWidth.chip * .8, child: cover),
            ])
          else ...[titles, AppSpace.gapSm, cover],
          AppSpace.gapSm,
          cols([
            AppField(controller: _d.descAr, label: t('الوصف بالعربي', 'Description (Arabic)'), maxLines: 4),
            AppField(controller: _d.descEn, label: t('الوصف بالإنجليزي', 'Description (English)'), ltr: true, maxLines: 4),
          ]),
          AppSpace.gapSm,
          cols([
            AppDropdown<String>(
              value: _d.kind,
              decoration: InputDecoration(labelText: t('النوع', 'Type')),
              items: [for (final k in kStoreKinds) DropdownMenuItem(value: k, child: Text(storeKindLabel(k)))],
              onChanged: (v) => _set(() => _d.kind = v ?? _d.kind),
            ),
            AppField(
              controller: _d.price,
              label: t('السعر${it == null || it.currency.isEmpty ? '' : ' (${currencySymbolFor(it.currency)})'}', 'Price${it == null || it.currency.isEmpty ? '' : ' (${it.currency})'}'),
              helper: t('0 = مجاني. تُحسب الضريبة حسب إعداد الدولة.', '0 = free. VAT follows the country setting.'),
              ltr: true,
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: moneyChars,
              onChanged: (_) => _set(() {}),
            ),
            AppField(
              controller: _d.points,
              label: t('السعر بالنقاط (اختياري)', 'Points price (optional)'),
              ltr: true,
              keyboard: TextInputType.number,
              inputFormatters: digits,
            ),
          ]),
          AppSpace.gapSm,
          cols([
            if (widget.categories.isNotEmpty)
              AppDropdown<int?>(
                value: widget.categories.any((x) => x.id == _d.categoryId) ? _d.categoryId : null,
                decoration: InputDecoration(labelText: t('التصنيف (اختياري)', 'Category (optional)')),
                items: [
                  DropdownMenuItem<int?>(value: null, child: Text(t('بدون', 'None'))),
                  for (final x in widget.categories) DropdownMenuItem<int?>(value: x.id, child: Text(x.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => _set(() => _d.categoryId = v),
              ),
            AppField(controller: _d.pages, label: t('عدد الصفحات (اختياري)', 'Pages (optional)'), ltr: true, keyboard: TextInputType.number, inputFormatters: digits),
          ]),
          AppSwitchTile(
            title: t('معفى من ضريبة القيمة المضافة', 'VAT exempt'),
            subtitle: t('مثل الكتب في بعض الدول.', 'Like books in some countries.'),
            value: _d.vatExempt,
            onChanged: (v) => _set(() => _d.vatExempt = v),
          ),
          if (it != null && it.price.vatPercent > 0 && !it.vatExempt)
            Text(
              t('يدفع الطالب ${money(it.price.gross, it.price.currency)} (منها ضريبة ${money(it.price.vat, it.price.currency)})',
                  'The student pays ${money(it.price.gross, it.price.currency)} (VAT ${money(it.price.vat, it.price.currency)})'),
              style: AppType.meta(context),
            ),
        ]);
      }),
      AppSpace.gapMd,

      // ── who it is for ──
      AppSectionCard(
        title: t('لمن هذا العنصر', 'Who it is for'),
        subtitle: t('اختياري: يساعد الطالب على إيجاده.', 'Optional: it helps students find it.'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          EduCountryPicker(
            countries: widget.countries,
            value: _d.country,
            onChanged: (v) {
              _set(() {
                _d.country = v;
                _d.stageId = _d.gradeId = _d.subjectId = null;
              });
              widget.actions.country(v);
            },
          ),
          if (widget.countries.length > 1) AppSpace.gapSm,
          EduStageGradePicker(
            stages: widget.stages,
            stageId: _d.stageId,
            gradeId: _d.gradeId,
            onChanged: (s, g, _) => _set(() {
              final same = s == _d.stageId && g == _d.gradeId;
              _d.stageId = same ? null : s;
              _d.gradeId = same ? null : g;
              _d.subjectId = null;
            }),
          ),
          if (subjects.isNotEmpty) ...[
            AppSpace.gapSm,
            AppDropdown<int?>(
              value: subjects.any((x) => x.id == _d.subjectId) ? _d.subjectId : null,
              decoration: InputDecoration(labelText: t('المادة (اختياري)', 'Subject (optional)')),
              items: [
                DropdownMenuItem<int?>(value: null, child: Text(t('بدون', 'None'))),
                for (final x in subjects) DropdownMenuItem<int?>(value: x.id, child: Text(x.name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => _set(() => _d.subjectId = v),
            ),
          ],
        ]),
      ),
      AppSpace.gapMd,

      // ── files (after the first save) ──
      AppSectionCard(
        title: t('الملفات', 'Files'),
        subtitle: it == null ? t('احفظ العنصر أولاً ثم ارفع ملفه.', 'Save the item first, then upload its file.') : t('PDF أو EPUB حتى 200 ميجابايت. تبقى الملفات خاصة.', 'PDF or EPUB up to 200 MB. Files stay private.'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _FileRow(
            label: t('ملف العنصر', 'Item file'),
            value: it == null || !it.hasFile ? t('لم يُرفع بعد', 'Not uploaded yet') : '${it.fileName ?? ''} ${storeSizeLabel(it.fileSize)}'.trim(),
            done: it?.hasFile ?? false,
            progress: widget.uploading['file'],
            onUpload: it == null ? null : () => widget.actions.upload('file'),
          ),
          AppSpace.gapSm,
          _FileRow(
            label: t('معاينة (اختياري)', 'Preview (optional)'),
            value: it?.hasPreview ?? false ? t('مرفوعة', 'Uploaded') : t('صفحات أو صورة يراها الطالب قبل الشراء', 'Pages or an image students see before buying'),
            done: it?.hasPreview ?? false,
            progress: widget.uploading['preview'],
            onUpload: it == null ? null : () => widget.actions.upload('preview'),
          ),
        ]),
      ),
      AppSpace.gapLg,

      // ── actions ──
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, alignment: WrapAlignment.end, children: [
        if (it != null)
          AppButton.ghost(label: t('حذف', 'Delete'), icon: Icons.delete_outline_rounded, onPressed: widget.saving ? null : widget.actions.delete),
        if (it != null && (it.status == 'published' || it.status == 'pending'))
          AppButton.secondary(label: t('إخفاء', 'Hide'), icon: Icons.visibility_off_rounded, onPressed: widget.saving ? null : widget.actions.hide),
        AppButton.secondary(
          label: t('حفظ', 'Save'),
          icon: Icons.save_rounded,
          busy: widget.saving,
          onPressed: _d.valid && !widget.saving ? () => widget.actions.save(_d.body()) : null,
        ),
        if (it != null && it.canPublish)
          AppButton.primary(label: t('نشر', 'Publish'), icon: Icons.publish_rounded, onPressed: widget.saving ? null : widget.actions.publish),
      ]),
      if (it != null && !it.hasFile && it.status != 'published') ...[
        AppSpace.gapXs,
        Text(t('ارفع ملف العنصر لتتمكن من نشره.', 'Upload the item file to publish it.'), style: AppType.meta(context).copyWith(color: c.textMedium), textAlign: TextAlign.end),
      ],
    ]);
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.label, required this.value, required this.done, this.progress, this.onUpload});
  final String label, value;
  final bool done;
  final double? progress;
  final VoidCallback? onUpload;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final busy = progress != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(done ? Icons.check_circle_rounded : Icons.description_outlined, size: AppIconSize.md, color: done ? c.success : c.textLight),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: AppType.bodyStrong(context), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(value, style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        ),
        AppSpace.gapXs,
        AppButton.tonal(
          label: done ? t('استبدال', 'Replace') : t('رفع', 'Upload'),
          icon: Icons.upload_rounded,
          size: AppButtonSize.sm,
          busy: busy,
          onPressed: busy ? null : onUpload,
        ),
      ]),
      if (busy) ...[
        AppSpace.gapXs,
        Semantics(
          label: t('جارٍ الرفع ${(progress! * 100).round()}٪', 'Uploading ${(progress! * 100).round()}%'),
          child: LinearProgressIndicator(value: progress, color: c.primary, backgroundColor: c.inputBg, minHeight: AppSpace.xxs),
        ),
      ],
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Super admin: review queue
// ═════════════════════════════════════════════════════════════════════════════

class StoreReviewQueueBody extends StatelessWidget {
  const StoreReviewQueueBody({super.key, required this.items, required this.onApprove, required this.onReject, this.busyId, this.loading = false});
  final List<StoreManageItem> items;
  final ValueChanged<StoreManageItem> onApprove;
  final ValueChanged<StoreManageItem> onReject;
  final int? busyId;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    // the redesign (SupFinance store review, reference row 022): what the queue is above the cards, three to a row
    final note = SupNote(icon: Icons.help_outline_rounded, tone: AppTone.info, dense: true, text: 'a2k_store_review_note'.tr);
    if (loading) return const AppListSkeleton(items: 3);
    if (items.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        note,
        AppSpace.gapMd,
        AppEmpty(
          icon: Icons.task_alt_rounded,
          title: t('لا شيء بانتظار المراجعة', 'Nothing waiting for review'),
          message: t('تظهر هنا العناصر التي يرسلها المعلمون للنشر.', 'Items teachers send for publishing show up here.'),
        ),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      note,
      AppSpace.gapMd,
      LayoutBuilder(
        builder: (context, box) => supGridOf(
          box.maxWidth,
          [for (final it in items) _ReviewCard(item: it, busy: busyId == it.id, onApprove: () => onApprove(it), onReject: () => onReject(it))],
          min: AppWidth.chip * 1.8,
        ),
      ),
    ]);
  }
}

/// One item waiting: the cover, the title, what it is, the price and preview chips, Approve and publish / Reject.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.item, required this.busy, required this.onApprove, required this.onReject});
  final StoreManageItem item;
  final bool busy;
  final VoidCallback onApprove, onReject;

  @override
  Widget build(BuildContext context) {
    final desc = AppConfig.lang == 'ar' ? item.descriptionAr : item.descriptionEn;
    final meta = [
      storeKindLabel(item.kind),
      if (item.fileName != null) item.fileName!.split('.').last.toUpperCase(),
      if ((item.pages ?? 0) > 0) t('${item.pages} صفحة', '${item.pages} pages'),
      if (item.updatedAt != null) shortDateTime(item.updatedAt),
    ].join(t('، ', ', '));
    return AppCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        StoreCoverThumb(url: item.coverUrl, width: AppTouch.min + AppSpace.lg),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(item.title, style: AppType.row(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: AppSpace.xxs),
            Text(meta, style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            if (desc.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xxs),
              Text(desc, style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
            AppSpace.gapXs,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
              AppStatusBadge(label: storePriceLine(item), tone: AppTone.warning, dense: true),
              if (item.hasPreview)
                AppStatusBadge(label: t('فيه معاينة', 'Has a preview'), tone: AppTone.success, dense: true)
              else
                AppStatusBadge(label: t('بلا معاينة', 'No preview'), tone: AppTone.danger, dense: true),
              if (!item.hasFile) AppStatusBadge(label: t('بلا ملف', 'No file'), tone: AppTone.danger, dense: true),
            ]),
            AppSpace.gapSm,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              AppButton.primary(
                label: 'a2k_store_approve'.tr,
                icon: Icons.check_rounded,
                size: AppButtonSize.sm,
                busy: busy,
                onPressed: busy ? null : onApprove,
              ),
              AppButton.danger(
                label: t('رفض', 'Reject'),
                dangerOutline: true,
                size: AppButtonSize.sm,
                onPressed: busy ? null : onReject,
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// The reason of a rejection (sent to the owner with the notice). Pops the text, or null.
class StoreRejectSheet extends StatefulWidget {
  const StoreRejectSheet({super.key, required this.title});
  final String title;

  @override
  State<StoreRejectSheet> createState() => _StoreRejectSheetState();
}

class _StoreRejectSheetState extends State<StoreRejectSheet> {
  final _ctl = TextEditingController();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _ctl.text.trim().isNotEmpty;
    // the redesign (SupFinance reject item): the kit's danger-toned sheet head
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: AppSheetContent(
        title: t('رفض «${widget.title}»', 'Reject "${widget.title}"'),
        subtitle: t('يعود العنصر مسودةً ويصل السبب لصاحبه.', 'The item goes back to draft and its owner gets the reason.'),
        icon: Icons.block_rounded,
        tone: AppTone.danger,
        children: [
          AppField(controller: _ctl, label: t('السبب', 'Reason'), maxLines: 3, maxLength: 500, onChanged: (_) => setState(() {})),
          AppSpace.gapMd,
          Row(children: [
            Expanded(child: AppButton.secondary(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(context).pop())),
            AppSpace.gapSm,
            Expanded(child: AppButton.danger(label: t('رفض', 'Reject'), onPressed: ready ? () => Navigator.of(context).pop(_ctl.text.trim()) : null)),
          ]),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Super admin: orders
// ═════════════════════════════════════════════════════════════════════════════

const kStoreOrderStatuses = ['pending', 'paid', 'failed', 'cancelled', 'refunded'];

class StoreOrdersBody extends StatefulWidget {
  const StoreOrdersBody({
    super.key,
    required this.orders,
    required this.status,
    required this.onStatus,
    required this.onExport,
    this.state = AppTableState.ready,
    this.onRetry,
    this.hasMore = false,
    this.loadingMore = false,
    this.onLoadMore,
    this.showExport = true,
  });

  final List<StoreOrderRow> orders;
  final String? status;
  final ValueChanged<String?> onStatus;
  final VoidCallback onExport;
  final AppTableState state;
  final VoidCallback? onRetry;
  final bool hasMore, loadingMore;
  final VoidCallback? onLoadMore;

  /// The card's own Export button (off when the page's hero carries it).
  final bool showExport;

  @override
  State<StoreOrdersBody> createState() => _StoreOrdersBodyState();
}

/// The redesign (SupFinance store, reference row 021): one card with the status chips (and "needs a refund"), a
/// search over the loaded orders, then the orders as a table (cards on phones).
class _StoreOrdersBodyState extends State<StoreOrdersBody> {
  String _q = '';
  bool _refundOnly = false;

  bool _match(StoreOrderRow o) {
    if (_refundOnly && !o.needsRefund) return false;
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '#${o.id}'.contains(q) || '${o.id}' == q || o.userName.toLowerCase().contains(q) || (o.username ?? '').toLowerCase().contains(q);
  }

  String _total(StoreOrderRow o) =>
      o.method == 'points' && o.pointsSpent != null ? t('${o.pointsSpent} نقطة', '${o.pointsSpent} pts') : money(o.total, o.currency);

  String _totalLine(StoreOrderRow o) => o.method == 'points'
      ? 'a2k_store_by_points'.tr
      : o.vatAmount > 0
          ? '${'a2k_tr_vat'.tr} ${money(o.vatAmount, o.currency)}'
          : '';

  Widget _badges(StoreOrderRow o) => Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
        AppStatusBadge(label: storeOrderStatusLabel(o.status), tone: storeOrderTone(o.status), dense: true),
        if (o.needsRefund) AppStatusBadge(label: t('يحتاج استرداداً', 'Needs refund'), tone: AppTone.danger, icon: Icons.undo_rounded, dense: true),
      ]);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final table = MediaQuery.sizeOf(context).width >= 700;
    final rows = widget.orders.where(_match).toList();
    final refunds = widget.orders.where((o) => o.needsRefund).length;
    final chips = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      AppChoiceChip(label: 'a2k_all'.tr, selected: widget.status == null && !_refundOnly, onTap: () {
        setState(() => _refundOnly = false);
        if (widget.status != null) widget.onStatus(null);
      }),
      for (final s in kStoreOrderStatuses)
        AppChoiceChip(label: storeOrderStatusLabel(s), selected: widget.status == s && !_refundOnly, onTap: () {
          setState(() => _refundOnly = false);
          widget.onStatus(s);
        }),
      AppChoiceChip(
        label: refunds > 0 ? '${'a2k_store_needs_refund'.tr} $refunds' : 'a2k_store_needs_refund'.tr,
        selected: _refundOnly,
        onTap: () => setState(() => _refundOnly = !_refundOnly),
      ),
    ]);
    final search = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppWidth.control),
      child: AppSearchField(hint: 'a2k_store_search'.tr, onChanged: (v) => setState(() => _q = v)),
    );
    final head = table
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: chips),
            AppSpace.gapSm,
            Flexible(child: search),
            if (widget.showExport) ...[
              AppSpace.gapXs,
              AppButton.secondary(label: t('تصدير', 'Export'), icon: Icons.ios_share_rounded, size: AppButtonSize.sm, onPressed: widget.orders.isEmpty ? null : widget.onExport),
            ],
          ])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            search,
            AppSpace.gapSm,
            chips,
            if (widget.showExport) ...[
              AppSpace.gapSm,
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton.secondary(label: t('تصدير', 'Export'), icon: Icons.ios_share_rounded, size: AppButtonSize.sm, onPressed: widget.orders.isEmpty ? null : widget.onExport),
              ),
            ],
          ]);

    Widget list;
    if (widget.state == AppTableState.loading) {
      list = const AppListSkeleton(items: 4);
    } else if (widget.state == AppTableState.error) {
      list = AppErrorState(onRetry: widget.onRetry);
    } else if (rows.isEmpty) {
      list = AppEmpty(icon: Icons.receipt_long_rounded, title: t('لا طلبات', 'No orders'), message: t('تظهر هنا مشتريات المتجر.', 'Store purchases show up here.'));
    } else if (table) {
      final hs = AppType.meta(context).copyWith(fontWeight: FontWeight.w700);
      Widget cells(List<(int, Widget)> xs) => Row(children: [for (final (f, w) in xs) Expanded(flex: f, child: w)]);
      list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          child: cells([
            (9, Text(t('رقم الطلب', 'Order'), style: hs)),
            (14, Text(t('المشتري', 'Buyer'), style: hs)),
            (20, Text(t('العناصر', 'Items'), style: hs)),
            (12, Text(t('الإجمالي', 'Total'), style: hs)),
            (11, Text(t('الطريقة', 'Method'), style: hs)),
            (15, Text(t('الحالة', 'Status'), style: hs)),
          ]),
        ),
        for (final o in rows)
          Container(
            constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.md),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
            child: cells([
              (9, Align(alignment: AlignmentDirectional.centerStart, child: Text('#${o.id}', textDirection: TextDirection.ltr, style: AppType.label(context).copyWith(color: c.textDark)))),
              (
                14,
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(o.userName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark)),
                  if (o.username != null) Text('@${o.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
              ),
              (20, Text(o.items.join(AppConfig.lang == 'ar' ? '، ' : ', '), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark))),
              (
                12,
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(_total(o), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                  if (_totalLine(o).isNotEmpty) Text(_totalLine(o), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
              ),
              (11, Text(storeMethodLabel(o.method), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context))),
              (15, _badges(o)),
            ]),
          ),
      ]);
    } else {
      list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final o in rows)
          Container(
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(o.userName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context))),
                Text('#${o.id}', textDirection: TextDirection.ltr, style: AppType.meta(context)),
              ]),
              Text(o.items.join(AppConfig.lang == 'ar' ? '، ' : ', '), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              AppSpace.gapXs,
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _badges(o)),
                AppSpace.gapXs,
                Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                  Text(_total(o), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                  Text(storeMethodLabel(o.method), style: AppType.meta(context)),
                ]),
              ]),
            ]),
          ),
      ]);
    }
    final more = widget.hasMore
        ? Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Center(
              child: widget.loadingMore ? const AppBusySpinner() : TextButton(onPressed: widget.onLoadMore, child: Text('a2k_show_more'.tr)),
            ),
          )
        : const SizedBox.shrink();
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.sm), child: head),
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs), child: list),
        more,
        AppSpace.gapSm,
      ]),
    );
  }
}

/// The orders as an Export Studio table (bilingual labels; the caller wraps it in `bilingualExport`).
AppTableExport storeOrdersExport(List<StoreOrderRow> orders, {String? status}) => AppTableExport(
      id: 'admin.store_orders',
      title: t('طلبات المتجر', 'Store orders'),
      filters: {if (status != null) t('الحالة', 'Status'): storeOrderStatusLabel(status)},
      columns: [
        AppExportColumn('id', t('رقم الطلب', 'Order'), type: AppColType.integer, locked: true, labels: const {'ar': 'رقم الطلب', 'en': 'Order'}),
        AppExportColumn('user', t('المشتري', 'Buyer'), labels: const {'ar': 'المشتري', 'en': 'Buyer'}),
        AppExportColumn('items', t('العناصر', 'Items'), labels: const {'ar': 'العناصر', 'en': 'Items'}),
        AppExportColumn('currency', t('العملة', 'Currency'), labels: const {'ar': 'العملة', 'en': 'Currency'}),
        AppExportColumn('subtotal', t('قبل الضريبة', 'Subtotal'), type: AppColType.money, total: AppTotal.sum, labels: const {'ar': 'قبل الضريبة', 'en': 'Subtotal'}),
        AppExportColumn('vat', t('الضريبة', 'VAT'), type: AppColType.money, total: AppTotal.sum, labels: const {'ar': 'الضريبة', 'en': 'VAT'}),
        AppExportColumn('total', t('الإجمالي', 'Total'), type: AppColType.money, total: AppTotal.sum, labels: const {'ar': 'الإجمالي', 'en': 'Total'}),
        AppExportColumn('points', t('النقاط', 'Points'), type: AppColType.integer, visible: false, labels: const {'ar': 'النقاط', 'en': 'Points'}),
        AppExportColumn('method', t('الطريقة', 'Method'), labels: const {'ar': 'الطريقة', 'en': 'Method'}),
        AppExportColumn('status', t('الحالة', 'Status'),
            type: AppColType.status, statusLabels: {for (final s in kStoreOrderStatuses) s: storeOrderStatusLabel(s)}, labels: const {'ar': 'الحالة', 'en': 'Status'}),
        AppExportColumn('created_at', t('التاريخ', 'Date'), type: AppColType.dateTime, labels: const {'ar': 'التاريخ', 'en': 'Date'}),
        AppExportColumn('paid_at', t('تاريخ الدفع', 'Paid at'), type: AppColType.dateTime, visible: false, labels: const {'ar': 'تاريخ الدفع', 'en': 'Paid at'}),
        AppExportColumn('needs_refund', t('يحتاج استرداداً', 'Needs refund'), labels: const {'ar': 'يحتاج استرداداً', 'en': 'Needs refund'}),
      ],
      rows: [
        for (final o in orders)
          {
            'id': o.id,
            'user': o.username == null ? o.userName : '${o.userName} (@${o.username})',
            'items': o.items.join(' / '),
            'currency': o.currency,
            'subtotal': o.subtotal,
            'vat': o.vatAmount,
            'total': o.total,
            'points': o.pointsSpent,
            'method': storeMethodLabel(o.method),
            'status': o.status,
            'created_at': o.createdAt,
            'paid_at': o.paidAt,
            'needs_refund': o.needsRefund ? t('نعم', 'Yes') : '',
          },
      ],
    );
