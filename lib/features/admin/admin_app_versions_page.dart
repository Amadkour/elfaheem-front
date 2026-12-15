// lib/features/admin/admin_app_versions_page.dart — App versions: ONE screen for what every platform's users are asked
// to update to and the builds behind it (D-309; it merges the former "Build & publish" and "Update prompt" tabs).
//
//   header      App versions · the ONE primary action "Build a version" (super admin, switch `admin.app_releases` on:
//               the Codemagic / runner page, deferred, D-171) · refresh
//   platforms   one card per platform (Android, iOS, Windows, macOS, Linux, Web): latest · minimum · "Who sees
//               what" (blocked / asked, can choose Later / nothing) · the live build behind it · what needs care
//               (no link, a legacy flag that also asked the newest version, a newer live build → "Use v…")
//   editor      one platform, pushed (UpdatePolicyEditorPage): Ask users to update · latest (+ "Use the live build")
//               · minimum (+ "Require the latest" / "No minimum") · the message ar / en (+ "Release notes") · the
//               store / download link · checks inline · the LIVE preview: who sees what, "Try a version", and the
//               very dialog users get (blocking or dismissible) with the message in the app's language
//   history     every update prompt row (the former list, AdminVersionsPage: toggle, edit, delete) one tap away
//
// The rules and the model: admin_update_policy.dart. Server: GET /app/policy, PUT /app/policy/{platform}; old apps keep
// reading GET /app/version-check, unchanged apart from additive fields.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../config/theme/theme_config_provider.dart';
import '../../core/routing/deferred_screens.dart';
import '../../core/version_check_service.dart' show UpdateDialog;
import '../../core/plural.dart';
import '../../core/app_digits.dart';
import '../../design/app_kit.dart';
import 'adm_frame.dart' show AdmLink;
import 'admin_common.dart';
import 'admin_providers.dart' show AdminVersionsProvider;
import 'admin_update_policy.dart';
import 'admin_versions_page.dart';
import 'app_releases/app_releases_page.dart' show AppReleasesPage, kAppReleasesFeatureKey;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_e.dart';
import 'sup/sup_parts_f.dart' show supGrid;

class AdminAppVersionsPage extends StatefulWidget {
  const AdminAppVersionsPage({super.key, this.provider});

  /// Tests hand a loaded provider in.
  final AdminUpdatePolicyProvider? provider;

  @override
  State<AdminAppVersionsPage> createState() => _AdminAppVersionsPageState();
}

class _AdminAppVersionsPageState extends State<AdminAppVersionsPage> {
  late final AdminUpdatePolicyProvider _p = widget.provider ?? AdminUpdatePolicyProvider();

  @override
  void initState() {
    super.initState();
    if (widget.provider == null) _p.load();
  }

  @override
  void dispose() {
    if (widget.provider == null) _p.dispose();
    super.dispose();
  }

  void _openBuild() => Navigator.of(context)
      .push(MaterialPageRoute(settings: const RouteSettings(name: AppReleasesPage.routeName), builder: (_) => deferredAppReleases()))
      .then((_) => _p.load());

  void _openHistory() =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminVersionsPage())).then((_) => _p.load());

  Future<void> _edit(UpdatePolicy policy, {UpdatePolicyDraft? start}) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => UpdatePolicyEditorPage(
          policy: policy,
          start: start,
          all: _p.items,
          onSave: (d) => _p.save(policy.platform, d),
          onSaveFor: _p.save,
        ),
      ));

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppConfig.disableListVersion,
      builder: (context, _, _) {
        final buildAvailable = isSuperNow(context) && !AppConfig.disableList.contains(kAppReleasesFeatureKey);
        return ChangeNotifierProvider<AdminUpdatePolicyProvider>.value(
          value: _p,
          child: Builder(builder: (context) {
            final p = context.watch<AdminUpdatePolicyProvider>();
            return SupPage(
              key: const ValueKey('admin_app_versions'),
              kicker: 'a2e_rel_kicker'.tr,
              headline: 'a2e_rel_head'.tr,
              line: 'a2e_rel_line'.tr,
              width: AppWidth.wide,
              ride: true,
              title: t('إصدارات التطبيق', 'App versions'),
              onRefresh: p.load,
              stats: updatePolicyStats(p.items),
              body: UpdatePolicyOverview(
                items: p.items,
                loading: p.isLoading && p.items.isEmpty,
                error: p.items.isEmpty ? p.error : null,
                onRetry: p.load,
                onRefresh: p.load,
                onEdit: (x) => _edit(x),
                onUseSuggestion: (x) => _edit(x, start: x.startDraft()),
                onOpenHistory: _openHistory,
              ),
              actions: [
                SupHeroButton(
                  key: const ValueKey('admin_app_versions.history'),
                  icon: Icons.history_rounded,
                  label: t('سجل رسائل التحديث', 'Update prompt history'),
                  onTap: _openHistory,
                ),
                if (buildAvailable)
                  AppButton.primary(
                    key: const ValueKey('admin_app_versions.build'),
                    icon: Icons.rocket_launch_rounded,
                    label: t('بناء إصدار', 'Build a version'),
                    onPressed: _openBuild,
                  ),
              ],
            );
          }),
        );
      },
    );
  }
}

/// "3 platforms" in the app's language.
String updatePlatformsText(int n) =>
    countText(n, ar1: 'منصة واحدة', ar2: 'منصتان', arFew: '{n} منصات', arMany: '{n} منصة', en1: '1 platform', en: '{n} platforms');

bool updatePolicyNeedsCare(UpdatePolicy p) =>
    p.legacyForce || p.legacyRecommend || p.suggestion != null || (p.enabled && !p.linkOk && updateNeedsLink(p.platform));

/// The hero's four figures: platforms, asking to update, to look at, prompts on record.
List<AppHeroStat> updatePolicyStats(List<UpdatePolicy> items) {
  if (items.isEmpty) return const [];
  final counted = items.where((p) => p.latestPct != null).toList();
  if (counted.isNotEmpty) {
    // the reference's four: platforms, on the latest, blocked until they update, builds ready to publish
    int w(UpdatePolicy p) => p.sessions > 0 ? p.sessions : 1;
    final devices = counted.fold<int>(0, (s, p) => s + w(p));
    double avg(double? Function(UpdatePolicy) f) => counted.fold<double>(0, (s, p) => s + (f(p) ?? 0) * w(p)) / devices;
    return [
      AppHeroStat(value: appNumber(items.length), label: t('منصات', 'Platforms')),
      AppHeroStat(value: appPercent(avg((p) => p.latestPct)), label: t('على آخر إصدار', 'On the latest version')),
      AppHeroStat(value: appPercent(avg((p) => p.blockedPct)), label: t('محجوبون حتى يحدّثوا', 'Blocked until they update')),
      AppHeroStat(value: appNumber(items.where((p) => p.suggestion != null).length), label: t('بناء جاهز للنشر', 'Build ready to publish')),
    ];
  }
  return [
    AppHeroStat(value: '${items.length}', label: t('منصات', 'Platforms')),
    AppHeroStat(value: '${items.where((p) => p.enabled).length}', label: t('تطلب التحديث', 'Asking to update')),
    AppHeroStat(value: '${items.where(updatePolicyNeedsCare).length}', label: t('تحتاج انتباهك', 'Need a look')),
    AppHeroStat(value: '${items.fold<int>(0, (s, p) => s + p.historyCount)}', label: t('رسالة في السجل', 'Prompts on record')),
  ];
}

/// The overview's body from plain values (the layout harness pumps it): the one newer-build notice, then a card per
/// platform, three to a row on wide windows.
class UpdatePolicyOverview extends StatelessWidget {
  const UpdatePolicyOverview({
    super.key,
    required this.items,
    required this.onEdit,
    this.onUseSuggestion,
    this.onOpenHistory,
    this.onRefresh,
    this.onRetry,
    this.loading = false,
    this.error,
  });

  final List<UpdatePolicy> items;
  final bool loading;
  final String? error;
  final ValueChanged<UpdatePolicy> onEdit;
  final ValueChanged<UpdatePolicy>? onUseSuggestion;

  /// The prompt history (the hero's button opens it).
  final VoidCallback? onOpenHistory;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) return const AppListSkeleton();
    if (error != null) return AppErrorState(message: error, onRetry: onRetry);
    final newer = items.where((p) => p.enabled && p.latest != null && p.suggestion != null).firstOrNull;
    final list = ListView(
      padding: SupPage.bodyPadding(context),
      children: [
        if (newer != null) ...[
          SupNote(
            key: const ValueKey('update_policy.newer'),
            lead: '${updatePlatformName(newer.platform)}:',
            text: t('هناك بناء منشور (${newer.suggestion!.latest}) أحدث مما تطلبه الرسالة (${newer.latest}).',
                'A live build (${newer.suggestion!.latest}) is newer than the version the prompt asks for (${newer.latest}).'),
            action: onUseSuggestion == null
                ? null
                : AppButton.secondary(
                    key: ValueKey('update_policy.${newer.platform}.use_top'),
                    label: t('اعتمد ${newer.suggestion!.latest}', 'Use ${newer.suggestion!.latest}'),
                    size: AppButtonSize.sm,
                    onPressed: () => onUseSuggestion!(newer),
                  ),
          ),
          AppSpace.gapMd,
        ],
        LayoutBuilder(
          builder: (context, box) => supGrid(box.maxWidth, [
            for (final p in items)
              UpdatePolicyCard(
                policy: p,
                onEdit: () => onEdit(p),
                onUseSuggestion: onUseSuggestion == null ? null : () => onUseSuggestion!(p),
              ),
          ], cell: AppWidth.control - AppSpace.xxl),
        ),
      ],
    );
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}

/// One platform on the overview: the live build, the latest and the minimum, who sees what, what needs care, Edit.
class UpdatePolicyCard extends StatelessWidget {
  const UpdatePolicyCard({super.key, required this.policy, required this.onEdit, this.onUseSuggestion});

  final UpdatePolicy policy;
  final VoidCallback onEdit;
  final VoidCallback? onUseSuggestion;

  @override
  Widget build(BuildContext context) {
    final p = policy;
    final rel = p.release;
    final sug = p.suggestion;
    final web = p.platform == 'web';
    final on = p.enabled && p.latest != null;
    final (tag, tone) = web
        ? (t('نشر تلقائي', 'Deploys itself'), AppTone.success)
        : rel != null
            ? (t('مباشر ${rel.version} (${rel.build})', 'Live ${rel.version} (${rel.build})'), AppTone.success)
            : on
                ? (t('مفعّل', 'On'), AppTone.info)
                : (t('متوقف', 'Off'), AppTone.neutral);
    final latest = web && !on ? t('دائمًا الأحدث', 'Always the newest') : (p.latest ?? '—');
    final minimum = web && !on ? '—' : (p.minimum ?? (on ? t('بدون حد أدنى', 'No minimum') : '—'));
    final actions = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.secondary(
            key: ValueKey('update_policy.${p.platform}.edit'),
            icon: Icons.edit_outlined,
            label: t('تعديل السياسة', 'Edit the policy'),
            size: AppButtonSize.sm,
            onPressed: onEdit,
          ),
          if (sug != null && onUseSuggestion != null)
            AppButton.ghost(
              key: ValueKey('update_policy.${p.platform}.use'),
              label: t('اعتمده', 'Use it'),
              size: AppButtonSize.sm,
              tooltip: t('يُملأ رقمه وملاحظاته', 'Its version and notes are filled in'),
              onPressed: onUseSuggestion,
            ),
        ]);
    return AppCard(
      key: ValueKey('update_policy.${p.platform}'),
      child: SupFooted(footer: actions, children: [
        Row(children: [
          SupGlyph(updatePlatformIcon(p.platform), tone: AppTone.neutral),
          AppSpace.gapSm,
          Expanded(
            child: Text(updatePlatformName(p.platform),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700)),
          ),
          AppSpace.gapXs,
          Flexible(child: AppStatusBadge(label: tag, tone: tone, dense: true)),
        ]),
        AppSpace.gapSm,
        Row(children: [
          Expanded(child: SupMiniStat(label: t('الأحدث', 'Latest'), value: latest, ltr: validUpdateVersion(latest))),
          AppSpace.gapXs,
          Expanded(child: SupMiniStat(label: t('الأدنى المسموح', 'Minimum allowed'), value: minimum, ltr: validUpdateVersion(minimum))),
        ]),
        if (web) ...[
          AppSpace.gapXs,
          Text(t('الويب يحمّل آخر نسخة دائمًا، ولا يحتاج إلى رسالة تحديث.', 'The web always loads the newest build, so it needs no update prompt.'),
              style: AppType.meta(context)),
        ],
        if (on && p.latestPct != null) ...[
          AppSpace.gapSm,
          UpdateAdoptionBar(latestPct: p.latestPct!, blockedPct: p.blockedPct ?? 0),
          AppSpace.gapSm,
          UpdateAdoptionLegend(latestPct: p.latestPct!, blockedPct: p.blockedPct ?? 0),
        ] else if (on) ...[
          AppSpace.gapSm,
          UpdateBandLegend(
            bands: updateBands(latest: p.latest, minimum: p.minimum, legacyForce: p.legacyForce, legacyRecommend: p.legacyRecommend),
          ),
        ] else if (!web) ...[
          AppSpace.gapXs,
          Text(t('لا يُطلب التحديث', 'Not asking to update'), style: AppType.meta(context)),
        ],
        if (p.legacyForce || p.legacyRecommend) ...[
          AppSpace.gapSm,
          SupNote(
            dense: true,
            text: t('إعداد قديم يطلب التحديث حتى من أحدث إصدار. احفظ السياسة لتصحيحه.',
                'An old setting also asks users on the newest version. Save the policy to fix it.'),
          ),
        ],
        if (p.enabled && !p.linkOk && updateNeedsLink(p.platform)) ...[
          AppSpace.gapSm,
          SupNote(dense: true, tone: AppTone.danger, text: t('لا رابط: زر التحديث لا يفتح شيئاً.', 'No link: the update button opens nothing.')),
        ],
        if (sug != null && onUseSuggestion != null) ...[
          AppSpace.gapSm,
          SupNote(dense: true, text: t('هناك بناء أحدث منشور ${sug.latest}.', 'A newer live build: ${sug.latest}.')),
        ],
      ]),
    );
  }
}

/// The colour of who-sees-what.
Color updateAskColor(BuildContext context, UpdateAsk a) => appKitTone(context, switch (a) {
      UpdateAsk.blocking => AppTone.danger,
      UpdateAsk.dismissible => AppTone.warning,
      UpdateAsk.none => AppTone.success,
    }).color;

/// The three shares of a platform's devices: blocked, asked and on the latest build.
List<(UpdateAsk, double)> _shares(double latestPct, double blockedPct) {
  final green = latestPct.clamp(0, 100).toDouble();
  final red = blockedPct.clamp(0, 100 - green).toDouble();
  return [(UpdateAsk.blocking, red), (UpdateAsk.dismissible, 100 - green - red), (UpdateAsk.none, green)];
}

/// The share of devices blocked (red), asked and still allowed (amber) and on the latest build (green), as one bar.
class UpdateAdoptionBar extends StatelessWidget {
  const UpdateAdoptionBar({super.key, required this.latestPct, required this.blockedPct});

  final double latestPct, blockedPct;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Row(children: [
            for (final (ask, v) in _shares(latestPct, blockedPct))
              if (v > 0)
                Expanded(
                  flex: (v * 10).round().clamp(1, 1000),
                  child: ColoredBox(color: updateAskColor(context, ask), child: const SizedBox(height: AppSpace.sm)),
                ),
          ]),
        ),
      );
}

/// The bar's legend: what each share sees, and how large it is.
class UpdateAdoptionLegend extends StatelessWidget {
  const UpdateAdoptionLegend({super.key, required this.latestPct, required this.blockedPct});

  final double latestPct, blockedPct;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (ask, v) in _shares(latestPct, blockedPct))
          _legendLine(context, ask,
              '${ask == UpdateAsk.none ? t('على آخر إصدار', 'On the latest version') : updateAskLabel(ask)}${t('،', ',')} ${appPercent(v)}'),
      ]);
}

Widget _legendLine(BuildContext context, UpdateAsk ask, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.hair),
      child: Row(children: [
        Container(
          width: AppSpace.xs,
          height: AppSpace.xs,
          decoration: BoxDecoration(color: updateAskColor(context, ask), borderRadius: BorderRadius.circular(AppSpace.hair)),
        ),
        AppSpace.gapXs,
        Expanded(
          child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: context.colors.textDark)),
        ),
      ]),
    );

/// "Who sees what" as the card's legend while the shares are unknown: a dot per band, the range and what they see.
class UpdateBandLegend extends StatelessWidget {
  const UpdateBandLegend({super.key, required this.bands});

  final List<UpdateBand> bands;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final b in bands) _legendLine(context, b.ask, '${updateAskLabel(b.ask)}${t('،', ',')} ${b.range}'),
      ]);
}

/// "Who sees what": one line per band.
class UpdateBandsView extends StatelessWidget {
  const UpdateBandsView({super.key, required this.bands, this.dense = false});

  final List<UpdateBand> bands;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    IconData icon(UpdateAsk a) => switch (a) {
          UpdateAsk.blocking => Icons.lock_rounded,
          UpdateAsk.dismissible => Icons.notifications_active_rounded,
          UpdateAsk.none => Icons.check_circle_rounded,
        };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final b in bands)
        Padding(
          padding: EdgeInsets.symmetric(vertical: dense ? AppSpace.xxs / 2 : AppSpace.xxs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon(b.ask), size: dense ? AppIconSize.sm : AppIconSize.md, color: updateAskColor(context, b.ask)),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: b.range, style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                  TextSpan(text: ' · ${updateAskLabel(b.ask)}', style: AppType.meta(context)),
                ]),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ]),
        ),
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Editor ("رسالة التحديث")
// ═════════════════════════════════════════════════════════════════════════════

/// One platform's policy, pushed from the overview; with [all] the hero carries a tab per platform.
class UpdatePolicyEditorPage extends StatefulWidget {
  const UpdatePolicyEditorPage({
    super.key,
    required this.policy,
    required this.onSave,
    this.start,
    this.all = const [],
    this.onSaveFor,
    this.history,
  });

  final UpdatePolicy policy;
  final UpdatePolicyDraft? start;
  final Future<Map<String, String>?> Function(UpdatePolicyDraft) onSave;

  /// Every platform (the hero's tabs); empty: no tabs.
  final List<UpdatePolicy> all;

  /// Saves another platform than [policy]'s (the tabs); [onSave] is used for [policy]'s own.
  final Future<Map<String, String>?> Function(String platform, UpdatePolicyDraft draft)? onSaveFor;

  /// The prompt history rows (tests); null: loaded from GET /app/.
  final List<Map<String, dynamic>>? history;

  @override
  State<UpdatePolicyEditorPage> createState() => _UpdatePolicyEditorPageState();
}

class _UpdatePolicyEditorPageState extends State<UpdatePolicyEditorPage> {
  late UpdatePolicy _policy = widget.policy;
  late UpdatePolicyDraft? _start = widget.start;
  bool _dirty = false;

  List<UpdatePolicy> get _tabs => widget.all.where((p) => p.platform != 'web' || p.platform == widget.policy.platform).toList();

  Future<void> _pick(int i) async {
    final next = _tabs[i];
    if (next.platform == _policy.platform) return;
    if (_dirty && !await appConfirmDiscard(context)) return;
    if (!mounted) return;
    setState(() {
      _policy = next;
      _start = null;
      _dirty = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = _policy;
    final tabs = _tabs;
    final own = p.platform == widget.policy.platform;
    return SupPage(
      key: const ValueKey('update_policy_editor'),
      kicker: 'a2e_prompt_kicker'.tr,
      headline: 'a2e_prompt_head'.tr,
      line: 'a2e_prompt_line'.tr,
      ride: true,
      title: t('رسالة التحديث', 'Update prompt'),
      tabs: tabs.length > 1 && widget.onSaveFor != null ? [for (final x in tabs) AppTabItem(updatePlatformName(x.platform))] : null,
      tab: tabs.indexWhere((x) => x.platform == p.platform).clamp(0, tabs.isEmpty ? 0 : tabs.length - 1),
      onTab: _pick,
      body: UpdatePolicyEditor(
        key: ValueKey('update_policy_editor.${p.platform}'),
        policy: p,
        start: own ? _start : null,
        history: widget.history,
        onDirty: (v) => _dirty = v,
        onSave: (d) => own || widget.onSaveFor == null ? widget.onSave(d) : widget.onSaveFor!(p.platform, d),
        onSaved: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}

class UpdatePolicyEditor extends StatefulWidget {
  const UpdatePolicyEditor({super.key, required this.policy, required this.onSave, this.start, this.onSaved, this.onDirty, this.history});

  final UpdatePolicy policy;
  final UpdatePolicyDraft? start;
  final Future<Map<String, String>?> Function(UpdatePolicyDraft) onSave;
  final VoidCallback? onSaved;
  final ValueChanged<bool>? onDirty;
  final List<Map<String, dynamic>>? history;

  @override
  State<UpdatePolicyEditor> createState() => _UpdatePolicyEditorState();
}

class _UpdatePolicyEditorState extends State<UpdatePolicyEditor> {
  late final UpdatePolicyDraft _start = widget.start ?? widget.policy.startDraft();
  late bool _enabled = _start.enabled;
  late final _latest = TextEditingController(text: _start.latest);
  late final _min = TextEditingController(text: _start.minimum);
  late final _msgAr = TextEditingController(text: _start.messageAr);
  late final _msgEn = TextEditingController(text: _start.messageEn);
  late final _url = TextEditingController(text: _start.storeUrl);
  final _try = TextEditingController();
  Map<String, String> _serverErr = const {};
  bool _busy = false;
  bool _touched = false;

  /// The minimum the force sheet already confirmed (Save does not ask twice).
  String? _forceOk;

  @override
  void dispose() {
    for (final x in [_latest, _min, _msgAr, _msgEn, _url, _try]) {
      x.dispose();
    }
    super.dispose();
  }

  UpdatePolicyDraft get _draft => UpdatePolicyDraft(
        enabled: _enabled,
        latest: _latest.text,
        minimum: _min.text,
        messageAr: _msgAr.text,
        messageEn: _msgEn.text,
        storeUrl: _url.text,
      );

  void _changed([String? _]) {
    setState(() {
      _touched = true;
      _serverErr = const {};
    });
    widget.onDirty?.call(true);
  }

  void _set(TextEditingController ctl, String v) {
    ctl.text = v;
    _changed();
  }

  /// Back to what the page opened with.
  void _undo() {
    setState(() {
      _enabled = _start.enabled;
      _latest.text = _start.latest;
      _min.text = _start.minimum;
      _msgAr.text = _start.messageAr;
      _msgEn.text = _start.messageEn;
      _url.text = _start.storeUrl;
      _touched = false;
      _serverErr = const {};
      _forceOk = null;
    });
    widget.onDirty?.call(false);
  }

  /// The force sheet: who is blocked, then the minimum becomes the latest.
  Future<bool> _askForce(String v, {required bool saving}) async {
    final name = updatePlatformName(widget.policy.platform);
    final r = await showSupConfirm(
      context,
      icon: Icons.lock_outline_rounded,
      danger: true,
      title: saving
          ? t('ترفع أقل إصدار مسموح إلى $v؟', 'Raise the minimum to $v?')
          : t('تجعل $v إصدارًا إجباريًا؟', 'Make $v required?'),
      message: t('يتوقف التطبيق عند كل من يستخدم إصدارًا أقدم على $name حتى يحدّث.',
          'Everyone on $name with an older version is stopped until they update.'),
      consequences: [
        SupConseq(
            widget.policy.latestPct == null || saving
                ? t('يُحجب من يستخدم إصدارًا أقدم من $v عند أول فتح للتطبيق', 'Anyone older than $v is blocked the next time they open the app')
                : t('يُحجب ${appPercent(100 - widget.policy.latestPct!)} من مستخدمي $name عند أول فتح للتطبيق',
                    '${appPercent(100 - widget.policy.latestPct!)} of the people on $name are blocked the next time they open the app'),
            tone: AppTone.danger),
        SupConseq(t('لا يمكنهم تأجيل الرسالة، وعليهم التحديث', 'They cannot choose Later; they must update')),
        SupConseq(t('الأفضل أن تفعله بعد آخر حصة في اليوم', 'Best done after the last class of the day'), tone: AppTone.success),
      ],
      confirmLabel: saving ? t('نعم، احفظ', 'Yes, save') : t('نعم، اجعله إجباريًا', 'Yes, make it required'),
    );
    if (r == null || !mounted) return false;
    _forceOk = v;
    return true;
  }

  Future<void> _require() async {
    final v = _latest.text.trim();
    if (!validUpdateVersion(v)) return;
    if (await _askForce(v, saving: false)) _set(_min, v);
  }

  Future<void> _save() async {
    final d = _draft;
    final errs = validateUpdatePolicy(widget.policy.platform, d, hasReleaseLink: widget.policy.hasReleaseLink);
    if (errs.isNotEmpty) {
      setState(() => _touched = true);
      showAppNotice(errs.values.first, error: true);
      return;
    }
    // raising the minimum blocks people: say who, once
    final oldMin = widget.policy.enabled ? (widget.policy.minimum ?? '') : '';
    final newMin = d.minimum.trim();
    if (d.enabled && newMin.isNotEmpty && newMin != _forceOk && (oldMin.isEmpty || compareUpdateVersions(newMin, oldMin) > 0)) {
      if (!await _askForce(newMin, saving: true)) return;
    }
    setState(() => _busy = true);
    final r = await widget.onSave(d);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _serverErr = r ?? const {};
    });
    if (r == null) {
      widget.onDirty?.call(false);
      widget.onSaved?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.policy;
    final d = _draft;
    final errs = {
      if (_touched) ...validateUpdatePolicy(p.platform, d, hasReleaseLink: p.hasReleaseLink),
      ..._serverErr,
    };
    return ListView(padding: SupPage.bodyPadding(context), children: [
      SupSplit(
        main: [
          _form(context, p, errs),
          UpdatePromptHistoryCard(items: widget.history),
        ],
        side: [UpdatePromptPreview(policy: p, draft: d, tryController: _try, onTry: _changed)],
      ),
      AppSpace.gapLg,
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppButton.primary(
          key: const ValueKey('update_policy.save'),
          icon: Icons.check_rounded,
          label: t('حفظ السياسة', 'Save the policy'),
          busy: _busy,
          onPressed: _save,
        ),
        AppButton.ghost(
          key: const ValueKey('update_policy.undo'),
          label: t('تراجع', 'Undo'),
          onPressed: _touched ? _undo : null,
        ),
      ]),
    ]);
  }

  Widget _form(BuildContext context, UpdatePolicy p, Map<String, String> errs) {
    final sug = p.suggestion;
    final rel = p.release;
    final relNotes = (rel?.notesAr ?? '').isNotEmpty || (rel?.notesEn ?? '').isNotEmpty;
    final latest = AppField(
      controller: _latest,
      label: t('أحدث إصدار', 'Latest version'),
      hint: '2.1.0',
      ltr: true,
      errorText: errs['latest_version'],
      suffix: sug == null || sug.latest == _latest.text.trim()
          ? null
          : AdmLink(
              key: const ValueKey('update_policy.use_live'),
              label: t('استخدم المنشور', 'Use the live build'),
              onTap: () {
                _latest.text = sug.latest;
                if (sug.minimum.isNotEmpty && _min.text.trim().isEmpty) _min.text = sug.minimum;
                _changed();
              },
            ),
      onChanged: _changed,
    );
    final minimum = AppField(
      controller: _min,
      label: t('أقل إصدار مسموح', 'Minimum allowed'),
      hint: '1.5.0',
      ltr: true,
      errorText: errs['min_supported'],
      suffix: validUpdateVersion(_latest.text) && _min.text.trim() != _latest.text.trim()
          ? AdmLink(key: const ValueKey('update_policy.require'), label: t('اجعل الأحدث إجباريًا', 'Require the latest'), onTap: _require)
          : _min.text.trim().isEmpty
              ? null
              : AdmLink(label: t('بدون حد أدنى', 'No minimum'), onTap: () => _set(_min, '')),
      onChanged: _changed,
    );
    return SupBox(
      title: t('سياسة ${updatePlatformName(p.platform)}', '${updatePlatformName(p.platform)} policy'),
      children: [
        AppSwitchTile(
          title: t('اطلب من المستخدمين التحديث', 'Ask users to update'),
          subtitle: t('عند إيقافه لا تظهر أي رسالة، حتى للإصدارات القديمة', 'When off, no prompt shows, not even to old versions'),
          value: _enabled,
          onChanged: (v) {
            setState(() => _enabled = v);
            _changed();
          },
        ),
        if (p.kind == 'releases')
          Text(
            t('بدون إصدار هنا يتبع ${updatePlatformName(p.platform)} الإصدار المنشور من «بناء إصدار».',
                'Without a version here, ${updatePlatformName(p.platform)} follows its live build from Build a version.'),
            style: AppType.meta(context),
          ),
        AppSpace.gapSm,
        SupFields([latest, minimum]),
        AppSpace.gapSm,
        AppField(controller: _msgAr, label: t('نص الرسالة (عربي)', 'Message (Arabic)'), maxLines: 2, onChanged: _changed),
        AppSpace.gapSm,
        AppField(controller: _msgEn, label: t('نص الرسالة (English)', 'Message (English)'), maxLines: 2, ltr: true, onChanged: _changed),
        if (relNotes)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AdmLink(
              key: const ValueKey('update_policy.use_notes'),
              label: t('خذه من ملاحظات الإصدار', 'Take it from the release notes'),
              onTap: () {
                if ((rel?.notesAr ?? '').isNotEmpty) _msgAr.text = rel!.notesAr!;
                if ((rel?.notesEn ?? '').isNotEmpty) _msgEn.text = rel!.notesEn!;
                _changed();
              },
            ),
          ),
        if (updateNeedsLink(p.platform)) ...[
          AppSpace.gapSm,
          AppField(
            controller: _url,
            label: t('رابط التحديث', 'Update link'),
            hint: switch (p.platform) {
              'android' => 'https://play.google.com/store/apps/details?id=…',
              'ios' => 'https://apps.apple.com/app/id…',
              _ => 'https://…',
            },
            helper: p.hasReleaseLink
                ? t('الزر يفتح رابط الإصدار المنشور؛ هذا الرابط احتياطي.', 'The button opens the live build’s link; this one is the fallback.')
                : null,
            errorText: errs['store_url'],
            ltr: true,
            keyboard: TextInputType.url,
            onChanged: _changed,
          ),
        ],
      ],
    );
  }
}

/// The last update prompts (GET /app/): version, platform, kind, on or off; "All" opens the full list.
class UpdatePromptHistoryCard extends StatefulWidget {
  const UpdatePromptHistoryCard({super.key, this.items});

  /// The rows (tests); null: loaded here.
  final List<Map<String, dynamic>>? items;

  @override
  State<UpdatePromptHistoryCard> createState() => _UpdatePromptHistoryCardState();
}

class _UpdatePromptHistoryCardState extends State<UpdatePromptHistoryCard> {
  AdminVersionsProvider? _p;

  @override
  void initState() {
    super.initState();
    if (widget.items == null) _p = AdminVersionsProvider()..load();
  }

  @override
  void dispose() {
    _p?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    if (p == null) return _card(context, widget.items!);
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) => p.items.isEmpty ? const SizedBox.shrink() : _card(context, p.items),
    );
  }

  Widget _card(BuildContext context, List<Map<String, dynamic>> rows) {
    final shown = rows.take(4).toList();
    return SupBox(
      title: t('سجل رسائل التحديث', 'Update prompt history'),
      trailing: AdmLink(
        label: t('الكل', 'All'),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminVersionsPage())),
      ),
      children: [
        for (var i = 0; i < shown.length; i++) _row(context, shown[i], last: i == shown.length - 1),
      ],
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> v, {required bool last}) {
    final force = v['force_update'] == true;
    final rec = v['recommend_update'] == true;
    final active = v['is_active'] == true;
    final platform = '${v['platform'] ?? ''}';
    return SupRow(last: last, children: [
      Text('${v['version'] ?? ''}',
          textDirection: TextDirection.ltr,
          style: AppType.row(context).copyWith(fontWeight: FontWeight.w700, color: context.colors.textDark)),
      Expanded(
        child: Text(platform.isEmpty || platform == 'all' ? t('الكل', 'All') : updatePlatformName(platform),
            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      ),
      Flexible(
        child: Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, alignment: WrapAlignment.end, children: [
      AppStatusBadge(
        dense: true,
        label: force ? t('إجباري', 'Required') : (rec ? t('موصى به', 'Recommended') : t('اختياري', 'Optional')),
        tone: force ? AppTone.danger : (rec ? AppTone.info : AppTone.neutral),
      ),
      AppStatusBadge(
        dense: true,
        label: active ? t('نشط', 'Active') : t('غير نشط', 'Inactive'),
        tone: active ? AppTone.success : AppTone.neutral,
      ),
        ]),
      ),
    ]);
  }
}

/// The live preview: the very dialog users get on a phone, who sees what, and "Try a version". It previews what a
/// save stores, so a legacy flag (cleared by the save) is not drawn.
class UpdatePromptPreview extends StatefulWidget {
  const UpdatePromptPreview({super.key, required this.policy, required this.draft, this.tryController, this.onTry});

  final UpdatePolicy policy;
  final UpdatePolicyDraft draft;
  final TextEditingController? tryController;
  final ValueChanged<String>? onTry;

  @override
  State<UpdatePromptPreview> createState() => _UpdatePromptPreviewState();
}

class _UpdatePromptPreviewState extends State<UpdatePromptPreview> {
  bool _blocking = false; // the tab picked when both kinds exist

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = widget.draft;
    final valid = d.enabled && validUpdateVersion(d.latest);
    final bands = valid ? updateBands(latest: d.latest, minimum: d.minimum) : const <UpdateBand>[];
    final asks = bands.map((b) => b.ask).toSet();
    final canBlock = asks.contains(UpdateAsk.blocking), canAsk = asks.contains(UpdateAsk.dismissible);
    final blocking = canBlock && (!canAsk || _blocking);
    final tryV = widget.tryController?.text.trim() ?? '';
    final tried = tryV.isEmpty || !valid ? null : updatePolicyAnswer(tryV, latest: d.latest, minimum: d.minimum);
    final mine = (AppConfig.lang == 'ar' ? d.messageAr : d.messageEn).trim();
    final notes = mine.isNotEmpty ? mine : (AppConfig.lang == 'ar' ? d.messageEn : d.messageAr).trim();
    return SupBox(
      title: t('معاينة', 'Preview'),
      children: [
        if (!valid)
          Text(
            d.enabled
                ? t('أدخل أحدث إصدار لترى ما يراه المستخدمون.', 'Enter the latest version to see what users get.')
                : t('متوقف: لا يرى أحد على ${updatePlatformName(widget.policy.platform)} رسالة تحديث.',
                    'Off: nobody on ${updatePlatformName(widget.policy.platform)} sees an update prompt.'),
            style: AppType.body(context).copyWith(color: c.textMedium),
          )
        else ...[
          if (canBlock && canAsk) ...[
            AppTabs(
              items: [
                AppTabItem(t('قابلة للتأجيل', 'Dismissible'), icon: Icons.notifications_active_rounded),
                AppTabItem(t('إجبارية', 'Blocking'), icon: Icons.lock_rounded),
              ],
              index: blocking ? 1 : 0,
              expand: true,
              onChanged: (i) => setState(() => _blocking = i == 1),
            ),
            AppSpace.gapSm,
          ],
          if (canBlock || canAsk)
            UpdatePhoneFrame(
              child: UpdateDialog(
                key: const ValueKey('update_policy.preview_dialog'),
                force: blocking,
                version: d.latest.trim(),
                notes: notes,
                source: widget.policy.buttonSource(d),
                onUpdate: () {},
                onLater: () {},
              ),
            )
          else
            Text(t('لا أحد يرى رسالة بهذه الإعدادات.', 'Nobody sees a prompt with these settings.'),
                style: AppType.body(context).copyWith(color: c.textMedium)),
          AppSpace.gapMd,
          UpdateBandsView(bands: bands, dense: true),
          if (widget.tryController != null) ...[
            AppSpace.gapMd,
            AppField(controller: widget.tryController!, label: t('جرّب إصدارًا', 'Try a version'), hint: '1.4.0', ltr: true, onChanged: widget.onTry),
            if (tried != null) ...[
              AppSpace.gapSm,
              SupNote(
                key: const ValueKey('update_policy.try_result'),
                dense: true,
                tone: switch (tried) {
                  UpdateAsk.blocking => AppTone.danger,
                  UpdateAsk.dismissible => AppTone.warning,
                  UpdateAsk.none => AppTone.success,
                },
                text: validUpdateVersion(tryV)
                    ? switch (tried) {
                        UpdateAsk.blocking => t('$tryV محجوب حتى يحدّث.', '$tryV is blocked until it updates.'),
                        UpdateAsk.dismissible => t('يرى $tryV رسالة يمكنه تأجيلها ٣ أيام.', '$tryV sees a prompt it can put off for 3 days.'),
                        UpdateAsk.none => t('لا يظهر شيء لـ $tryV.', '$tryV sees nothing.'),
                      }
                    : t('رقم غير صالح', 'Not a valid version'),
              ),
            ],
          ],
        ],
      ],
    );
  }
}

/// A phone drawn around [child]: the frame, a notch, the app's page dimmed behind it (the preview of a dialog).
class UpdatePhoneFrame extends StatelessWidget {
  const UpdatePhoneFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget bone(double h, Color color) => Container(
          height: h,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.tile)),
        );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppWidth.control - AppWidth.chip + AppSpace.xxl),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.xs),
          decoration: BoxDecoration(color: c.textDark, borderRadius: BorderRadius.circular(AppRadius.hero + AppSpace.xs)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.hero),
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: Stack(children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: c.background,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xl, AppSpace.sm, AppSpace.sm),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          bone(AppSpace.xxxl, c.primary),
                          AppSpace.gapXs,
                          bone(AppSpace.xxl, c.cardBg),
                          AppSpace.gapXs,
                          bone(AppSpace.xxxl, c.cardBg),
                        ]),
                      ),
                    ),
                  ),
                  Positioned.fill(child: ColoredBox(color: appScrimColor(context))),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.xxl),
                    child: Theme(
                      data: Theme.of(context).copyWith(
                        dialogTheme: Theme.of(context).dialogTheme.copyWith(insetPadding: const EdgeInsets.all(AppSpace.sm)),
                      ),
                      // the dialog keeps its phone width and scales down in a narrow frame
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: SizedBox(width: AppWidth.control - AppSpace.xl - AppSpace.md, child: child),
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      margin: const EdgeInsets.only(top: AppSpace.xs),
                      width: AppSpace.xxxl + AppSpace.lg,
                      height: AppSpace.md,
                      decoration: BoxDecoration(color: c.textDark, borderRadius: BorderRadius.circular(AppRadius.pill)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
