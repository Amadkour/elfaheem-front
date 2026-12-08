// lib/features/quran/memo/plan_list_page.dart — the student's memorising plans: what each one covers, how far it is, and
// start / edit / pause / resume / delete.
//
//   QuranPlansPage   GET /me/quran/plans (and the surahs' names); 403 `quran_hub_off` draws the section's own switch
//   QuranPlansView   plain values (test/ui/hubs_quran_layout_test.dart). Look: Stu2Quran `screen=memo`
//   quranPlanTitle   "Surah Al-Mulk" · "Pages 1–5" · "Juz 30"
//
// A plan's button is today's ayat once U3b's page is there (quran_routes.dart), and until then the reader at the plan's
// next ayah. Deleting archives the plan on the server: what was memorised stays.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/core/plural.dart' show daysText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart' show quranOff;
import 'package:flutter_education_app/features/quran/quran_doors.dart' show QuranHubOffCard;
import 'package:flutter_education_app/features/quran/quran_routes.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'plan_sheet.dart';
import 'plan_text.dart';

class QuranPlansPage extends StatefulWidget {
  const QuranPlansPage({super.key, this.api});

  final QuranHubApi? api;

  @override
  State<QuranPlansPage> createState() => _QuranPlansPageState();
}

class _QuranPlansPageState extends State<QuranPlansPage> {
  late final QuranHubApi _api = widget.api ?? QuranHubApi();
  List<QuranMemoPlan>? _plans;
  int _max = 0;
  QuranSurahIndex? _index;
  Object? _error;
  int? _busyId;
  bool _turningOn = false;

  bool get _off => quranOff() || quranMemorizeOff();

  @override
  void initState() {
    super.initState();
    if (!_off) _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final index = _api.surahs()..ignore(), plans = _api.plans();
      // both are asked at once; the plans' refusal (the switch is off) is the one to show
      final p = await plans;
      final i = await index;
      if (!mounted) return;
      setState(() {
        _plans = p.items;
        _max = p.max;
        _index = i;
      });
    } catch (e) {
      if (!mounted) return;
      // a failed refresh keeps the plans on the page (but never past the switch)
      if (_plans == null || ApiException.from(e).code == 'quran_hub_off') {
        setState(() => _error = e);
      } else {
        showAppNotice(isConnectionFailure(e) ? needsConnectionText() : apiErrorText(ApiException.from(e)), error: true);
      }
    }
  }

  Future<void> _turnOn() async {
    if (offlineBlocked()) return;
    setState(() => _turningOn = true);
    try {
      await _api.saveHub(enabled: true);
      if (!mounted) return;
      showAppNotice('hub_q_on_ok'.tr);
      await _load();
    } catch (e) {
      if (mounted) showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    } finally {
      if (mounted) setState(() => _turningOn = false);
    }
  }

  Future<void> _edit([QuranMemoPlan? plan]) async {
    final i = _index, all = _plans;
    if (i == null || all == null) return;
    if (plan == null && _max > 0 && all.length >= _max) {
      showAppNotice('hub_q_limit'.tr.replaceAll('{n}', appNumber(_max)), error: true);
      return;
    }
    if (offlineBlocked()) return;
    final saved = await showQuranPlanSheet(context, index: i, api: _api, plan: plan);
    if (saved == null || !mounted) return;
    showAppNotice((plan == null ? 'hub_q_created' : 'hub_q_saved').tr);
    _put(saved);
  }

  void _put(QuranMemoPlan p) => setState(() {
        final all = _plans ?? const [];
        _plans = all.any((x) => x.id == p.id) ? [for (final x in all) x.id == p.id ? p : x] : [p, ...all];
      });

  Future<void> _change(QuranMemoPlan p, Future<void> Function() call, String done) async {
    if (_busyId != null || offlineBlocked()) return;
    setState(() => _busyId = p.id);
    try {
      await call();
      if (mounted) showAppNotice(done.tr);
    } catch (e) {
      final x = ApiException.from(e);
      if (!mounted) return;
      showAppNotice(apiErrorText(x), error: true);
      // changed on another device: show what is there now
      if (x.code == 'quran_plan_not_found' || x.code == 'quran_plan_done' || x.code == 'quran_hub_off') await _load();
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _toggle(QuranMemoPlan p) {
    final pause = p.state == 'active';
    return _change(p, () async {
      final r = await _api.updatePlan(p.id, state: pause ? 'paused' : 'active');
      if (mounted) _put(r);
    }, pause ? 'hub_q_paused_ok' : 'hub_q_resumed_ok');
  }

  Future<void> _delete(QuranMemoPlan p) async {
    final ok = await appConfirm(context,
        message: 'hub_q_delete_ask'.tr.replaceAll('{p}', quranPlanTitle(p, quranNames(_index))), danger: true, confirmLabel: 'hub_q_delete'.tr);
    if (!ok || !mounted) return;
    await _change(p, () async {
      await _api.deletePlan(p.id);
      if (mounted) setState(() => _plans = [for (final x in _plans ?? const <QuranMemoPlan>[]) if (x.id != p.id) x]);
    }, 'hub_q_deleted_ok');
  }

  Future<void> _open(QuranMemoPlan p) async {
    if (p.state == 'active' && quranTodayReady) {
      await openQuranToday(context, planId: p.id);
      if (mounted) _load(); // what was learned there counts here
      return;
    }
    await openQuranReader(context, quranPlanPlace(p));
  }

  @override
  Widget build(BuildContext context) {
    final p = _plans, e = _error;
    final code = e == null ? null : ApiException.from(e).code;
    final Widget body;
    if (_off || code == 'feature_disabled') {
      body = AppEmpty(icon: Icons.event_busy_rounded, title: 'hub_q_memo_unavailable'.tr, message: 'hub_q_unavailable_sub'.tr);
    } else if (code == 'quran_hub_off') {
      body = SdHeroList(
        hero: AppHero(title: 'hub_q_plans'.tr, subtitle: 'hub_q_plans_sub'.tr, wipe: false),
        children: [QuranHubOffCard(onTurnOn: _turnOn, busy: _turningOn)],
      );
    } else if (e != null) {
      body = isConnectionFailure(e) ? AppNeedsConnection(onRetry: _load) : AppErrorState(message: apiErrorText(ApiException.from(e)), onRetry: _load);
    } else if (p == null) {
      body = const AppListSkeleton(items: 4);
    } else {
      body = QuranPlansView(
        plans: p,
        surahName: quranNames(_index),
        today: quranTodayReady,
        busyId: _busyId,
        onNew: _edit,
        onEdit: _edit,
        onToggle: _toggle,
        onDelete: _delete,
        onOpen: _open,
        onRefresh: _load,
      );
    }
    return SdArea(
      area: AppArea.quran,
      child: BasePage(width: AppWidth.content, appBar: ScreenAppBar(title: 'hub_q_plans'.tr), child: SafeArea(child: body)),
    );
  }
}

class QuranPlansView extends StatelessWidget {
  const QuranPlansView({
    super.key,
    required this.plans,
    required this.surahName,
    this.today = false,
    this.busyId,
    this.onNew,
    this.onEdit,
    this.onToggle,
    this.onDelete,
    this.onOpen,
    this.onRefresh,
  });

  final List<QuranMemoPlan> plans;
  final String Function(int surah) surahName;

  /// A plan's button opens today's ayat (else the reader).
  final bool today;

  /// The plan a change is being saved for.
  final int? busyId;
  final VoidCallback? onNew;
  final ValueChanged<QuranMemoPlan>? onEdit, onToggle, onDelete, onOpen;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    // the running plans first, the finished ones last
    int rank(QuranMemoPlan p) => switch (p.state) { 'active' => 0, 'paused' => 1, _ => 2 };
    final sorted = [for (var r = 0; r < 3; r++) ...plans.where((p) => rank(p) == r)];
    final active = plans.where((p) => p.state == 'active').toList();
    final add = AppButton.hot(key: const ValueKey('quran.plan.new'), label: 'hub_q_plan_new'.tr, icon: Icons.add_rounded, onPressed: onNew);
    final hero = AppHero(
      title: 'hub_q_plans'.tr,
      subtitle: 'hub_q_plans_sub'.tr,
      wipe: false,
      stats: plans.isEmpty
          ? const []
          : [
              AppHeroStat(value: appNumber(active.length), label: 'hub_q_stat_active'.tr),
              AppHeroStat(value: appNumber(active.fold(0, (a, p) => a + p.dailyGoal)), label: 'hub_q_stat_daily'.tr),
              AppHeroStat(value: appNumber(active.fold(0, (a, p) => a + p.ayatLearned)), label: 'hub_q_stat_learned'.tr),
            ],
      headAction: wide && plans.isNotEmpty ? add : null,
      actions: [if (!wide && plans.isNotEmpty) add],
    );
    final list = SdHeroList(hero: hero, width: AppWidth.content, children: [
      if (plans.isEmpty)
        AppCard(
          child: AppEmpty(
            key: const ValueKey('quran.plan.empty'),
            icon: Icons.event_available_rounded,
            title: 'hub_q_plan_none'.tr,
            message: 'hub_q_plan_none_sub'.tr,
            actionLabel: 'hub_q_plan_start'.tr,
            onAction: onNew,
            hot: true,
          ),
        )
      else
        LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth >= Breakpoints.mobile && sorted.length > 1 ? 2 : 1;
          return Column(children: [
            for (var i = 0; i < sorted.length; i += cols) ...[
              if (i > 0) const SizedBox(height: AppSpace.md),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (var j = i; j < i + cols; j++) ...[
                  if (j > i) const SizedBox(width: AppSpace.md),
                  Expanded(child: j < sorted.length ? _card(sorted[j]) : const SizedBox.shrink()),
                ],
              ]),
            ],
          ]);
        }),
    ]);
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }

  Widget _card(QuranMemoPlan p) => QuranPlanCard(
        key: ValueKey('quran.plan.${p.id}'),
        plan: p,
        surahName: surahName,
        today: today,
        busy: busyId == p.id,
        onOpen: onOpen == null ? null : () => onOpen!(p),
        onEdit: onEdit == null ? null : () => onEdit!(p),
        onToggle: onToggle == null ? null : () => onToggle!(p),
        onDelete: onDelete == null ? null : () => onDelete!(p),
      );
}

class QuranPlanCard extends StatelessWidget {
  const QuranPlanCard(
      {super.key, required this.plan, required this.surahName, this.today = false, this.busy = false, this.onOpen, this.onEdit, this.onToggle, this.onDelete});

  final QuranMemoPlan plan;
  final String Function(int surah) surahName;
  final bool today, busy;
  final VoidCallback? onOpen, onEdit, onToggle, onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = plan;
    final done = p.state == 'done', active = p.state == 'active';
    final next = p.next, left = p.daysLeft;
    final facts = quranJoin([
      if (!done) 'hub_q_a_day'.tr.replaceAll('{a}', quranAyatText(p.dailyGoal)),
      if (active && left != null && left > 0) 'hub_q_left'.tr.replaceAll('{d}', daysText(left)),
    ]);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(quranPlanTitle(p, surahName), maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          AppStatusBadge(
            label: 'hub_q_state_${done ? 'done' : (active ? 'active' : 'paused')}'.tr,
            tone: done ? AppTone.success : (active ? AppTone.brand : AppTone.neutral),
            icon: done ? Icons.check_rounded : (active ? null : Icons.pause_rounded),
            dense: true,
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        QuranPlanBar(plan: p),
        if (facts.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xs),
          Text(facts, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
        if (!done && next != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text('hub_q_next_at'.tr.replaceAll('{s}', surahName(next.surah)).replaceAll('{n}', appDigits('${next.ayah}')),
              style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
        const SizedBox(height: AppSpace.md),
        Row(children: [
          Expanded(
            child: AppButton(
              key: ValueKey('quran.plan.open.${p.id}'),
              label: (active && today ? 'hub_q_today' : (done || next == null ? 'hub_q_read_plan' : 'hub_q_read_next')).tr,
              variant: active ? AppButtonVariant.primary : AppButtonVariant.secondary,
              expand: true,
              onPressed: busy ? null : onOpen,
            ),
          ),
          if (!done) ...[
            const SizedBox(width: AppSpace.xs),
            AppIconButton(
              key: ValueKey('quran.plan.toggle.${p.id}'),
              icon: active ? Icons.pause_rounded : Icons.play_arrow_rounded,
              tooltip: (active ? 'hub_q_pause' : 'hub_q_resume').tr,
              busy: busy,
              onPressed: busy ? null : onToggle,
            ),
            const SizedBox(width: AppSpace.xxs),
            AppIconButton(
                key: ValueKey('quran.plan.edit.${p.id}'), icon: Icons.edit_outlined, tooltip: 'hub_q_plan_edit'.tr, onPressed: busy ? null : onEdit),
          ],
          const SizedBox(width: AppSpace.xxs),
          AppIconButton(
              key: ValueKey('quran.plan.delete.${p.id}'),
              icon: Icons.delete_outline_rounded,
              tooltip: 'hub_q_delete'.tr,
              danger: true,
              onPressed: busy ? null : onDelete),
        ]),
      ]),
    );
  }
}

/// "12 of 30 ayat memorised" with the bar and the percent.
class QuranPlanBar extends StatelessWidget {
  const QuranPlanBar({super.key, required this.plan});

  final QuranMemoPlan plan;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = plan;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
          child: Text('hub_q_learned_of'.tr.replaceAll('{n}', appNumber(p.ayatLearned)).replaceAll('{t}', quranAyatText(p.ayatTotal)),
              style: AppType.label(context).copyWith(color: c.textDark)),
        ),
        const SizedBox(width: AppSpace.xs),
        Text(appPercent(p.percent, decimals: 0), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: AppSpace.xs),
      ExcludeSemantics(child: AppProgressBar(value: p.percent.clamp(0, 100), height: AppSpace.xs, color: c.kit.ok.color)),
    ]);
  }
}
