// lib/features/admin/landing/admin_landing_page.dart
//
// Super admin → "Landing page": the rate limit of the public numbers + the real reviews featured as testimonials.
// Owns the loading / saving state; every widget it draws takes plain values (landing_admin_widgets.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;

import 'package:flutter_education_app/core/app_identity.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/core/share/app_links.dart' show AppLink;
import 'package:flutter_education_app/core/share/external_link.dart' show openExternalLink;
import 'package:provider/provider.dart';

import '../admin_common.dart' show t, trp;
import '../admin_providers.dart' show AdminThemesProvider;
import '../admin_theme_page.dart' show AdminThemesPanel;
import 'landing_admin_api.dart';
import 'landing_admin_widgets.dart';
import '../sup/sup_kit.dart';
import '../sup/sup_parts_e.dart';
import '../sup/sup_parts_e_site.dart';

String landingTitle() => t('الصفحة الرئيسية للموقع', 'Landing page');

class AdminLandingPage extends StatefulWidget {
  const AdminLandingPage({super.key, this.initialTab = 0, this.themes});

  /// The tab to open on: 0 sections · 1 reviews · 2 protection · 3 theme.
  final int initialTab;

  /// Tests hand a loaded themes provider in.
  final AdminThemesProvider? themes;

  @override
  State<AdminLandingPage> createState() => _AdminLandingPageState();
}

class _AdminLandingPageState extends State<AdminLandingPage> {
  LandingOverview? _saved;
  String? _error;
  bool _savingRate = false;
  bool _savingList = false;

  LandingRateLimit _rate = const LandingRateLimit();
  List<LandingReview> _list = [];
  late int _tab = widget.initialTab;
  late bool _themeSeen = widget.initialTab == 3;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get _rateDirty => _saved != null && _rate != _saved!.rateLimit;

  bool get _listDirty {
    final s = _saved;
    if (s == null) return false;
    final a = [for (final r in s.testimonials) r.id];
    final b = [for (final r in _list) r.id];
    if (a.length != b.length) return true;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return true;
    }
    return false;
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final o = await LandingAdminApi.load();
      if (!mounted) return;
      setState(() {
        _saved = o;
        _rate = o.rateLimit;
        _list = List.of(o.testimonials);
      });
    } catch (e) {
      if (mounted) setState(() => _error = landingErrorText(e));
    }
  }

  Future<void> _saveRate() async {
    setState(() => _savingRate = true);
    try {
      final o = await LandingAdminApi.saveRateLimit(_rate);
      if (!mounted) return;
      setState(() {
        _saved = LandingOverview(
            rateLimit: o.rateLimit,
            minPerMinute: o.minPerMinute,
            maxPerMinute: o.maxPerMinute,
            testimonials: _saved?.testimonials ?? o.testimonials);
        _rate = o.rateLimit;
      });
      showAppNotice(t('تم حفظ حد الطلبات', 'Request limit saved'));
    } catch (e) {
      showAppNotice(landingErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _savingRate = false);
    }
  }

  Future<void> _saveList() async {
    setState(() => _savingList = true);
    try {
      final o = await LandingAdminApi.saveTestimonials([for (final r in _list) r.id]);
      if (!mounted) return;
      setState(() {
        final s = _saved;
        _saved = LandingOverview(
            rateLimit: s?.rateLimit ?? o.rateLimit,
            minPerMinute: o.minPerMinute,
            maxPerMinute: o.maxPerMinute,
            testimonials: o.testimonials);
        _list = List.of(o.testimonials);
      });
      showAppNotice(t('تم حفظ الآراء المعروضة', 'Testimonials saved'));
    } catch (e) {
      showAppNotice(landingErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _savingList = false);
    }
  }

  void _reorder(int from, int to) {
    setState(() {
      // onReorderItem already hands over the adjusted index
      _list.insert(to, _list.removeAt(from));
    });
  }

  Future<void> _add() async {
    final picked = await showAppSheet<List<LandingReview>>(context, (_) => LandingCandidatesSheet(initial: _list));
    if (picked != null && mounted) setState(() => _list = picked);
  }

  /// "Publish the changes": what a save would change, confirmed in the reference's sheet, then both saves.
  Future<void> _publish() async {
    final s = _saved;
    if (s == null) return;
    if (!_rateDirty && !_listDirty) {
      showAppNotice('a2e_site_nothing_to_publish'.tr);
      return;
    }
    final ok = await showSupConfirm(
      context,
      icon: Icons.rocket_launch_outlined,
      title: 'a2e_site_publish_title'.tr,
      message: 'a2e_site_publish_line'.tr,
      confirmLabel: 'a2e_site_publish_now'.tr,
      consequences: landingPublishConsequences(saved: s, rate: _rate, reviews: _list, rateDirty: _rateDirty, listDirty: _listDirty),
    );
    if (ok == null || !mounted) return;
    if (_rateDirty) await _saveRate();
    if (_listDirty && mounted) await _saveList();
  }

  void _openSite() => openExternalLink('${AppLink.site}/', webOnlyWindowName: '_blank');

  @override
  Widget build(BuildContext context) {
    final s = _saved;
    final dirty = (_rateDirty ? 1 : 0) + (_listDirty ? 1 : 0);
    return SupPage(
      title: landingTitle(),
      kicker: 'a2_site_kicker'.tr,
      headline: 'a2_landing_head'.tr,
      line: 'a2e_site_landing_line'.tr,
      width: AppWidth.wide,
      dirty: dirty > 0,
      onRefresh: _load,
      actions: [
        SupHeroButton(key: const ValueKey('landing.preview'), label: 'a2e_site_full_preview'.tr, icon: Icons.visibility_outlined, onTap: _openSite),
        AppButton.primary(
          key: const ValueKey('landing.publish'),
          label: 'a2e_site_publish'.tr,
          icon: Icons.rocket_launch_outlined,
          busy: _savingRate || _savingList,
          onPressed: s == null ? null : _publish,
        ),
      ],
      stats: s == null
          ? const []
          : [
              AppHeroStat(value: '${_list.length} ${'a2e_site_of'.tr} $kLandingMaxTestimonials', label: 'a2e_site_stat_reviews'.tr),
              AppHeroStat(
                value: _rate.enabled ? '${_rate.perMinute}' : 'a2e_site_off'.tr,
                label: 'a2e_site_stat_rate'.tr,
              ),
              AppHeroStat(value: '${kSupSiteSections.length}', label: 'a2e_site_stat_sections'.tr),
              AppHeroStat(
                value: dirty > 0 ? 'a2e_site_draft'.tr : 'a2e_site_live'.tr,
                label: dirty > 0
                    ? countText(dirty, ar1: 'فيه تعديل ما انتشر', ar2: 'فيه تعديلين ما انتشروا', arFew: 'فيه {n} تعديلات ما انتشرت', arMany: 'فيه {n} تعديل ما انتشر', en1: '1 change not published', en: '{n} changes not published')
                    : 'a2e_site_all_published'.tr,
              ),
            ],
      tabs: [
        supTab('a2e_site_tab_sections'.tr),
        supTab('a2e_site_tab_reviews'.tr),
        supTab('a2e_site_tab_protection'.tr),
        supTab('a2e_site_tab_theme'.tr),
      ],
      tab: _tab,
      onTab: (i) => setState(() {
        _tab = i;
        if (i == 3) _themeSeen = true;
      }),
      body: s == null
          ? (_error != null
              ? Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    AppBanner(icon: Icons.cloud_off_rounded, color: context.colors.danger, text: _error!),
                    const SizedBox(height: AppSpace.sm),
                    Align(child: AppButton.tonal(label: t('إعادة المحاولة', 'Try again'), onPressed: _load)),
                  ]),
                )
              : const AppListSkeleton(items: 4))
          : SupTabStack(index: _tab, children: [
              ListView(padding: SupPage.bodyPadding(context), children: [
                SupSplit(
                  sideWidth: AppWidth.strip,
                  main: [
                    SupSiteSectionsCard(
                      reviews: _list.length,
                      onOpen: (src) => setState(() => _tab = src == SupSiteSource.reviews ? 1 : 2),
                    ),
                  ],
                  side: [
                    SupSitePreviewCard(
                      name: AppIdentity.instance.name.isEmpty ? 'NextBrain' : AppIdentity.instance.name,
                      tagline: AppIdentity.instance.tagline,
                      host: Uri.parse(AppLink.site).host,
                      onOpen: _openSite,
                    ),
                  ],
                ),
              ]),
              ListView(padding: SupPage.bodyPadding(context), children: [
                LandingTestimonialsCard(
                  reviews: _list,
                  dirty: _listDirty,
                  saving: _savingList,
                  onReorder: _reorder,
                  onRemove: (id) => setState(() => _list.removeWhere((r) => r.id == id)),
                  onAdd: _add,
                  onSave: _saveList,
                ),
              ]),
              ListView(padding: SupPage.bodyPadding(context), children: [
                LandingProtectionTab(
                  rate: _rate,
                  minPerMinute: s.minPerMinute,
                  maxPerMinute: s.maxPerMinute,
                  dirty: _rateDirty,
                  saving: _savingRate,
                  onChanged: (v) => setState(() => _rate = v),
                  onSave: _saveRate,
                ),
              ]),
              // the theme presets load the first time the tab is opened
              _themeSeen || widget.themes != null
                  ? ChangeNotifierProvider<AdminThemesProvider>(
                      create: (_) => widget.themes ?? (AdminThemesProvider()..load()),
                      child: Builder(
                        builder: (context) => ListView(
                          padding: SupPage.bodyPadding(context),
                          children: const [AdminThemesPanel()],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ]),
    );
  }
}

/// What "Publish the changes" will change, as the confirm sheet's lines.
List<SupConseq> landingPublishConsequences({
  required LandingOverview saved,
  required LandingRateLimit rate,
  required List<LandingReview> reviews,
  required bool rateDirty,
  required bool listDirty,
}) =>
    [
      if (rateDirty)
        SupConseq(
          rate.enabled ? trp('a2e_site_pub_rate_on', {'n': rate.perMinute}) : 'a2e_site_pub_rate_off'.tr,
          tone: AppTone.success,
        ),
      if (listDirty)
        SupConseq(
          reviews.isEmpty ? 'a2e_site_pub_reviews_none'.tr : trp('a2e_site_pub_reviews', {'n': reviews.length}),
          tone: reviews.isEmpty ? AppTone.warning : AppTone.success,
        ),
      SupConseq('a2e_site_pub_minute'.tr, tone: AppTone.info),
    ];

/// The "Add reviews" sheet: loads the candidates (search, stars, kind, paging) and pops the new ordered selection.
class LandingCandidatesSheet extends StatefulWidget {
  const LandingCandidatesSheet({super.key, required this.initial});

  /// The reviews already featured, in order.
  final List<LandingReview> initial;

  @override
  State<LandingCandidatesSheet> createState() => _LandingCandidatesSheetState();
}

class _LandingCandidatesSheetState extends State<LandingCandidatesSheet> {
  // insertion-ordered: the featured ones first, then the newly ticked
  late final Map<int, LandingReview> _selected = {for (final r in widget.initial) r.id: r};
  final List<LandingReview> _items = [];
  String _q = '';
  int _minStars = 4;
  String? _kind;
  int _page = 1;
  int _total = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _gen = 0; // drops the answer of a superseded request

  @override
  void initState() {
    super.initState();
    _fetch(reset: true);
  }

  Future<void> _fetch({required bool reset}) async {
    final gen = ++_gen;
    setState(() {
      _error = null;
      if (reset) {
        _loading = true;
        _page = 1;
      } else {
        _loadingMore = true;
      }
    });
    try {
      final p = await LandingAdminApi.candidates(q: _q, minStars: _minStars, kind: _kind, page: reset ? 1 : _page + 1);
      if (!mounted || gen != _gen) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(p.items);
        _page = p.page;
        _total = p.total;
        _hasMore = p.hasMore;
      });
    } catch (e) {
      if (mounted && gen == _gen) setState(() => _error = landingErrorText(e));
    } finally {
      if (mounted && gen == _gen) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _toggle(LandingReview r) {
    if (_selected.containsKey(r.id)) {
      setState(() => _selected.remove(r.id));
    } else if (_selected.length >= kLandingMaxTestimonials) {
      showAppNotice(t('الحد الأقصى $kLandingMaxTestimonials تقييماً — أزل واحداً أولاً.',
          'At most $kLandingMaxTestimonials reviews — remove one first.'), error: true);
    } else {
      setState(() => _selected[r.id] = r);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(
      title: t('إضافة تقييمات', 'Add reviews'),
      children: [
        LandingCandidatesBody(
          items: _items,
          selectedIds: _selected.keys.toSet(),
          total: _total,
          loading: _loading,
          loadingMore: _loadingMore,
          hasMore: _hasMore,
          error: _error,
          minStars: _minStars,
          kind: _kind,
          onQuery: (q) {
            _q = q;
            _fetch(reset: true);
          },
          onMinStars: (s) {
            _minStars = s;
            _fetch(reset: true);
          },
          onKind: (k) {
            _kind = k;
            _fetch(reset: true);
          },
          onToggle: _toggle,
          onMore: () => _fetch(reset: false),
          onRetry: () => _fetch(reset: _items.isEmpty),
          onDone: () => Navigator.of(context).pop(_selected.values.toList()),
        ),
      ],
    );
  }
}
