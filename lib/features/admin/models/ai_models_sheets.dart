// lib/features/admin/models/ai_models_sheets.dart
//
// The AI Models page's sheets (D-152), all opened with showAppSheet:
//   ActivatePrompt   "Activate this model for <Role>?" with the health test's result; for Embedding the index
//                    warning, the server's estimate (what is missing, the measured time) and Rebuild now / Later
//                    (example 9), or "already built" and a plain Activate when every vector exists (B6 round 2)
//   ActivateFailure  why an activation stopped (failed checks or health test) — the old model keeps serving
//   LimitsSheet      a role's threads, RAM, max concurrency, priority, idle unload
//   AddModelSheet    a registry entry, a Hugging Face repo + files, an Ollama name, or a file URL + sha256
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../config/theme/theme_config_provider.dart';
import '../../../core/app_digits.dart' show appNumber;
import '../../../core/models_hub/hub_activation.dart' show HubRamCheck;
import '../../../core/models_hub/models_hub_api.dart';
import '../../../core/plural.dart';
import '../../../design/app_bidi.dart';
import '../../../design/app_kit.dart';
import '../../../design/app_tokens.dart';
import '../admin_common.dart' show t;
import '../sup/sup_parts_d.dart';
import 'ai_models_view.dart' show hubDay;
import 'models_hub_text.dart';

/// What the person chose in [ActivatePrompt].
enum ActivateChoice { cancel, activate, reindexNow, reindexLater }

/// The embedding warning (example 9), one place for the prompt and the tests. [partial]: some of the new model's
/// vectors are already built (it was used before), only the rest is built.
String embeddingWarningText({bool partial = false}) => partial
    ? t('هذا يغيّر طريقة فهرسة المستندات. بعض متجهات هذا النموذج مبنية مسبقاً ويجب بناء الباقي. البناء الآن في الخلفية أم لاحقاً؟',
        'This changes how documents are indexed. Part of this model\'s vectors are already built; the rest must be built. Build them now in the background or later?')
    : t('هذا يغيّر طريقة فهرسة المستندات. يجب إعادة بناء فهرس المستندات (RAG). إعادة البناء الآن في الخلفية أم لاحقاً؟',
        'This changes how documents are indexed. The RAG index must be rebuilt. Rebuild now in the background or later?');

String _items(int n) => countText(n, ar1: 'عنصر واحد', ar2: 'عنصران', arFew: '{n} عناصر', arMany: '{n} عنصرًا', en1: '1 item', en: '{n} items');
String _chunks(int n) => countText(n, ar1: 'مقطع واحد', ar2: 'مقطعان', arFew: '{n} مقاطع', arMany: '{n} مقطعًا', en1: '1 chunk', en: '{n} chunks');
String _answers(int n) => countText(n,
    ar1: 'إجابة محفوظة واحدة', ar2: 'إجابتان محفوظتان', arFew: '{n} إجابات محفوظة', arMany: '{n} إجابة محفوظة', en1: '1 saved answer', en: '{n} saved answers');

/// What a rebuild embeds and how long it takes: "1,230 items (1,200 chunks + 30 saved answers) · about 3 min (…)", or
/// for a model whose vectors are partly built "200 items of 1,230 still need vectors (200 chunks + 0 saved answers) · …".
String reindexEstimateText(HubReindex r) {
  final total = r.chunks + r.qa;
  final parts = '${_chunks(r.missingChunks)} + ${_answers(r.missingQa)}';
  final what = r.items < total
      ? t('يلزم بناء ${_items(r.items)} من أصل ${appNumber(total)} ($parts)', '${_items(r.items)} of ${appNumber(total)} still need vectors ($parts)')
      : '${_items(total)} ($parts)';
  final time = reindexTimeText(r);
  return time.isEmpty ? what : '$what · $time';
}

/// The rebuild time, from measured rebuilds only (the hub's `estimate`, B6 round 2): this model's own last rebuild → a
/// figure; only other models measured here → their range; nothing measured → no number. A hub without `estimate`
/// (older) → its `estimated_seconds`.
String reindexTimeText(HubReindex r) {
  final e = r.estimate;
  if (e == null) return hubDuration(r.estimatedSeconds);
  switch (e.basis) {
    case 'nothing_to_build':
      return '';
    case 'this_model' when e.seconds != null:
      return t('${hubDuration(e.seconds)} (حسب آخر إعادة بناء لهذا النموذج هنا)', '${hubDuration(e.seconds)} (measured on this model\'s last rebuild here)');
    case 'cached' when e.seconds != null:
      return t('${hubDuration(e.seconds)} (متجهاته كلها محفوظة مسبقاً في ذاكرة المتجهات)', '${hubDuration(e.seconds)} (every vector is already in the vector cache)');
    case 'other_models' when e.lowSeconds != null && e.highSeconds != null:
      // the hub's range: each measured model's per-item time as is and scaled by the two health-test speeds
      final lo = e.lowSeconds!, hi = e.highSeconds!;
      final one = e.models.length == 1;
      return hubSpan(lo) == hubSpan(hi)
          ? (one
              ? t('${hubDuration(lo)} (حسب نموذج آخر أُعيد البناء به هنا)', '${hubDuration(lo)} (going by another model rebuilt here)')
              : t('${hubDuration(lo)} (حسب نماذج أخرى أُعيد البناء بها هنا)', '${hubDuration(lo)} (going by other models rebuilt here)'))
          : (one
              ? t('بين ${hubSpan(lo)} و${hubSpan(hi)} (حسب نموذج آخر أُعيد البناء به هنا وسرعة اختبار كلٍّ منهما)',
                  'between ${hubSpan(lo)} and ${hubSpan(hi)} (going by another model rebuilt here and both models\' test speeds)')
              : t('بين ${hubSpan(lo)} و${hubSpan(hi)} (حسب نماذج أخرى أُعيد البناء بها هنا)',
                  'between ${hubSpan(lo)} and ${hubSpan(hi)} (going by other models rebuilt here)'));
    default:
      return t('المدة غير معروفة بعد: تُقاس عند أول إعادة بناء بهذا النموذج هنا', 'time not known yet — measured on this model\'s first rebuild here');
  }
}

/// Every vector of the new embedder is already built (B6 round 2): the switch needs no rebuild.
String vectorsReadyText(HubReindex r) => t(
    'متجهات هذا النموذج مبنية مسبقاً لكل المستندات (${_chunks(r.chunks)} + ${_answers(r.qa)})، فالتفعيل يبدّل الفهرس فوراً دون إعادة بناء.',
    'This model\'s vectors are already built for every document (${_chunks(r.chunks)} + ${_answers(r.qa)}), so activating switches the index at once — no rebuild.');

/// The reference's sheet (`.su-modal`): an optional toned mark, the title in the headline face, one line under it, the
/// body, then the buttons — side by side on a wide sheet, stacked (the main one on top) on a phone.
Widget _sheetBody(BuildContext context,
    {required String title, required List<Widget> children, required List<Widget> buttons, IconData? icon, AppTone tone = AppTone.warning, String? subtitle}) {
  final c = context.colors;
  final k = appKitTone(context, tone);
  // the mark and the title scroll with the body (a 320-wide phone with text at 130 % has no room to pin them); the
  // buttons stay pinned under it
  return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Flexible(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (icon != null) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(
                width: AppDashSize.avatarSm,
                height: AppDashSize.avatarSm,
                decoration: BoxDecoration(color: k.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
                child: Icon(icon, size: AppIconSize.lg, color: k.ink),
              ),
            ),
            const SizedBox(height: AppSpace.md),
          ],
          Text(title, style: AppType.headline(context).copyWith(color: c.textDark)),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(subtitle, style: AppType.meta(context)),
          ],
          AppSpace.gapSm,
          ...children,
        ]),
      ),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg),
      child: LayoutBuilder(builder: (context, box) {
        Widget sized(Widget b) => ConstrainedBox(constraints: const BoxConstraints(minHeight: AppTouch.min), child: b);
        if (box.maxWidth >= AppWidth.strip - AppSpace.xxl) {
          return Row(children: [
            for (var i = 0; i < buttons.length; i++) ...[if (i > 0) AppSpace.gapXs, Expanded(child: sized(buttons[i]))],
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = buttons.length - 1; i >= 0; i--) ...[if (i < buttons.length - 1) AppSpace.gapXs, sized(buttons[i])],
        ]);
      }),
    ),
  ]);
}

Widget _testBlock(BuildContext context, HubTest test, {bool head = true}) {
  final c = context.colors;
  final col = test.ok ? c.success : c.danger;
  final tint = appTintOn(context, col);
  return Container(
    padding: const EdgeInsets.all(AppSpace.md),
    decoration: BoxDecoration(color: tint, borderRadius: AppRadius.cardAll),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (head)
      Row(children: [
        Icon(test.ok ? Icons.verified_rounded : Icons.error_outline_rounded, color: appInkOn(context, col, tint), size: AppIconSize.md),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Text('${t('اختبار السلامة', 'Health test')}: ${hubTestLine(test)}',
              style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark)),
        ),
      ]),
      for (final ch in test.checks)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs, top: AppSpace.xxs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(ch.ok ? Icons.check_rounded : Icons.close_rounded,
                size: AppIconSize.sm, color: ch.ok ? c.textMedium : appInkOn(context, c.danger, tint)),
            AppSpace.gapXs,
            Expanded(
              child: Text('${ch.name}${ch.raw['text'] == null ? '' : ' — “${bidiIsolate('${ch.raw['text']}')}”'}',
                  style: AppType.meta(context).copyWith(color: ch.ok ? c.textMedium : appInkOn(context, c.danger, tint))),
            ),
          ]),
        ),
      if (test.error != null)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs, top: AppSpace.xxs),
          child: AutoDirText(test.error!, style: AppType.meta(context).copyWith(color: appInkOn(context, c.danger, tint))),
        ),
    ]),
  );
}

/// "Activate this model for (role)?" from plain values; the buttons pop the sheet with an [ActivateChoice].
class ActivatePrompt extends StatelessWidget {
  const ActivatePrompt({super.key, required this.role, required this.model, this.current, this.test, this.reindex, this.smaller = false});

  /// The new model is clearly smaller than the one serving now.
  final bool smaller;

  final String role;
  final String model;

  /// The model serving now (kept as the rollback).
  final String? current;
  final HubTest? test;

  /// Embedding only: the server's estimate; the warning and now / later show when it says a rebuild is required.
  final HubReindex? reindex;

  bool get _rebuild => role == 'embedding' && (reindex?.required ?? false);

  /// Embedding: the new model's vectors are all built already — a plain switch, no warning.
  bool get _ready => role == 'embedding' && !_rebuild && (reindex?.vectorsReady ?? false);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    void pop(ActivateChoice v) => Navigator.of(context).pop(v);
    final x = test;
    final ok = x?.ok ?? false;
    final since = x?.at == null ? '' : ' (${hubDay(x!.at!)})';
    final lines = <SupConsequence>[
      if (x != null && ok) SupConsequence('${t('اختبار السلامة', 'Health test')}: ${hubTestLine(x)}$since'),
      if (smaller)
        SupConsequence(
            t('أصغر من النموذج المُفعّل الآن، فقد تكون الإجابات أقصر', 'Smaller than the model active now, so answers may be shorter'),
            warn: true),
      if (current != null)
        SupConsequence(t('يصبح ${bidiIsolate(current!)} هو «السابق» وتستطيع الرجوع إليه بضغطة', '$current becomes the previous model; you can go back to it in one tap')),
    ];
    final wide = MediaQuery.sizeOf(context).width >= AppWidth.phoneMax;
    final buttons = _rebuild
        ? [
            AppButton.primary(
                key: const ValueKey('reindex_now'), expand: true, label: t('إعادة البناء الآن', 'Rebuild now'), onPressed: () => pop(ActivateChoice.reindexNow)),
            AppButton.secondary(
                key: const ValueKey('reindex_later'), expand: true, label: t('لاحقًا', 'Later'), onPressed: () => pop(ActivateChoice.reindexLater)),
            AppButton.ghost(label: t('إلغاء', 'Cancel'), onPressed: () => pop(ActivateChoice.cancel)),
          ]
        : [
            AppButton.primary(key: const ValueKey('confirm_activate'), expand: true, label: t('تفعيل', 'Activate'), onPressed: () => pop(ActivateChoice.activate)),
            AppButton.secondary(expand: true, label: t('إلغاء', 'Cancel'), onPressed: () => pop(ActivateChoice.cancel)),
          ];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SupGlyph(Icons.memory_rounded, supRoleTone(context), size: AppDashSize.avatarSm - AppSpace.hair),
        ),
        AppSpace.gapMd,
        Semantics(
          header: true,
          child: Text(t('تفعيل ${bidiIsolate(model)} لمهمة «${hubRoleName(role)}»؟', 'Activate $model for ${hubRoleName(role)}?'),
              style: AppType.pageTitle(context)),
        ),
        AppSpace.gapXs,
        Text(
          role == 'generation.chat' || role == 'generation'
              ? t('يبدأ المساعد الذكي استخدامه في الأسئلة الجديدة.', 'The assistant starts using it for new questions.')
              : t('تُنفَّذ الطلبات الجديدة لهذه المهمة به.', 'New requests of this task run on it.'),
          style: AppType.body(context).copyWith(color: c.textMedium, height: 1.7),
        ),
        if (lines.isNotEmpty) ...[AppSpace.gapMd, SupConsequenceBox(lines)],
        // what the model answered in its test, and every check of a test that did not pass
        if (x != null && (!ok || x.checks.any((e) => e.raw['text'] != null))) ...[AppSpace.gapSm, _testBlock(context, x, head: !ok)],
        if (_rebuild) ...[
          AppSpace.gapSm,
          SupBanner(
            key: const ValueKey('embedding_warning'),
            tone: SupBannerTone.warn,
            text: embeddingWarningText(partial: reindex!.items < reindex!.chunks + reindex!.qa),
          ),
          AppSpace.gapXs,
          Text(reindexEstimateText(reindex!),
              key: const ValueKey('reindex_estimate'), style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: c.textMedium)),
          const SizedBox(height: AppSpace.xxs),
          Text(
              t('يبقى البحث على النموذج الحالي حتى تكتمل المتجهات الجديدة، ثم يتحوّل الفهرس دفعة واحدة.',
                  'Search keeps the current model until the new vectors are all built; then the index switches at once.'),
              style: AppType.meta(context)),
        ] else if (_ready) ...[
          AppSpace.gapSm,
          SupBanner(key: const ValueKey('vectors_ready'), tone: SupBannerTone.ok, text: vectorsReadyText(reindex!)),
        ] else if (role == 'embedding' && reindex != null && !reindex!.known) ...[
          AppSpace.gapSm,
          SupBanner(text: t('تعذّر سؤال فهرس المستندات عن حجمه الآن.', 'The document index could not be asked for its size now.')),
        ],
        AppSpace.gapLg,
        if (wide && buttons.length == 2)
          Row(children: [Expanded(child: buttons[1]), AppSpace.gapSm, Expanded(child: buttons[0])])
        else
          for (final (i, b) in buttons.indexed) ...[if (i > 0) AppSpace.gapXs, b],
      ]),
    );
  }
}

/// Why an activation stopped; the old model keeps serving.
class ActivateFailure extends StatelessWidget {
  const ActivateFailure({super.key, required this.role, required this.model, this.current, this.test, this.checks = const [], this.message});

  final String role, model;
  final String? current;
  final HubTest? test;
  final List<HubCheck> checks;

  /// The server's own text (a 409 checks_failed / embedding_dim_unsupported …).
  final String? message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final failing = checks.where((x) => !x.ok).toList();
    return _sheetBody(
      context,
      title: t('لم يُفعَّل النموذج', 'The model was not activated'),
      children: [
        Text(model, style: AppType.section(context).copyWith(color: c.textDark)),
        const SizedBox(height: AppSpace.sm),
        if (message != null) ...[
          AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: bidiIsolate(message!)),
          const SizedBox(height: AppSpace.sm),
        ],
        for (final ch in failing)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xxs),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.close_rounded, size: AppIconSize.sm, color: c.danger),
              AppSpace.gapXs,
              Expanded(child: Text(hubCheckLine(ch), style: AppType.body(context).copyWith(color: c.danger))),
            ]),
          ),
        if (test != null) _testBlock(context, test!),
        const SizedBox(height: AppSpace.sm),
        Text(
            current == null
                ? t('لم يتغيّر شيء في دور ${hubRoleName(role)}.', 'Nothing changed for ${hubRoleName(role)}.')
                : t('$current يبقى مُفعّلاً لدور ${hubRoleName(role)}.', '$current stays active for ${hubRoleName(role)}.'),
            style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: c.textMedium)),
      ],
      buttons: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('حسناً', 'OK')))],
    );
  }
}

/// 409 `checks_failed` on the RAM of all roles: the models that would be loaded together, their RAM and the budget.
class RamBudgetSheet extends StatelessWidget {
  const RamBudgetSheet({super.key, required this.role, required this.model, required this.ram, this.current});

  final String role, model;
  final String? current;
  final HubRamCheck ram;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _sheetBody(
      context,
      title: t('لا تتسع الذاكرة لهذا النموذج', 'Not enough memory for this model'),
      children: [
        Text(model, style: AppType.section(context).copyWith(color: c.textDark)),
        const SizedBox(height: AppSpace.sm),
        AppBanner(
            icon: Icons.memory_rounded,
            color: c.danger,
            text: t(
                'النماذج معاً تحتاج ${hubMb(ram.needMb)} والمتاح ${hubMb(ram.budgetMb)}${ram.overMb > 0 ? ' — الزيادة ${hubMb(ram.overMb)}' : ''}.',
                'Together the models need ${hubMb(ram.needMb)} but the budget is ${hubMb(ram.budgetMb)}${ram.overMb > 0 ? ' — over by ${hubMb(ram.overMb)}' : ''}.')),
        const SizedBox(height: AppSpace.sm),
        for (final i in ram.items)
          Padding(
            key: ValueKey('ram_item_${i.ref}'),
            padding: const EdgeInsets.only(bottom: AppSpace.xxs),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AutoDirText(hubRefLabel(i.ref), style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark)),
                  if (i.roles.isNotEmpty) Text(i.roles.map(hubRoleName).join(' · '), style: AppType.meta(context)),
                ]),
              ),
              const SizedBox(width: AppSpace.sm),
              Text(hubMb(i.ramMb), style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark)),
            ]),
          ),
        const SizedBox(height: AppSpace.sm),
        Text(
            t('اختر نموذجاً أصغر لإحدى المهام، أو أوقف نموذجاً لا تحتاجه. ',
                'Pick a smaller model for one of the tasks, or free a model you do not need. ') +
                (current == null
                    ? t('لم يتغيّر شيء في ${hubRoleName(role)}.', 'Nothing changed for ${hubRoleName(role)}.')
                    : t('$current يبقى مُفعّلاً.', '$current stays active.')),
            style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: c.textMedium)),
      ],
      buttons: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('حسناً', 'OK')))],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.label, required this.value, required this.min, required this.max, required this.onChanged, this.hint});

  final String label;
  final String? hint;
  final int value, min, max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            if (hint != null) Text(hint!, style: AppType.meta(context)),
          ]),
        ),
        IconButton(
          tooltip: t('أقل', 'Less'),
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline_rounded),
        ),
        SizedBox(width: AppSpace.xl + AppSpace.xxs, child: Text('$value', textAlign: TextAlign.center, style: AppType.figure(context))),
        IconButton(
          tooltip: t('أكثر', 'More'),
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline_rounded),
        ),
      ]),
    );
  }
}

/// A role's resource limits; pops with the body of `PUT /roles/{role}/limits` (every field).
class LimitsSheet extends StatefulWidget {
  const LimitsSheet({super.key, required this.role, required this.limits, this.cpuCount});

  final String role;
  final HubLimits limits;

  /// The server's cores (threads go up to it; 16 when unknown).
  final int? cpuCount;

  @override
  State<LimitsSheet> createState() => _LimitsSheetState();
}

class _LimitsSheetState extends State<LimitsSheet> {
  late int _threads = widget.limits.threads.clamp(1, _maxThreads);
  late int _concurrency = widget.limits.maxConcurrency.clamp(1, 16);
  late String _priority = widget.limits.priority;
  late final _ram = TextEditingController(text: '${widget.limits.ramMb}');
  late final _idle = TextEditingController(text: '${widget.limits.idleUnloadS}');

  int get _maxThreads => (widget.cpuCount ?? 16).clamp(1, 256);

  @override
  void dispose() {
    _ram.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _sheetBody(
      context,
      title: t('موارد ${hubRoleName(widget.role)}', '${hubRoleName(widget.role)} limits'),
      children: [
        _Stepper(
          label: t('الخيوط', 'Threads'),
          hint: t('أنوية المعالج لكل استدعاء (حتى $_maxThreads)', 'CPU cores per call (up to $_maxThreads)'),
          value: _threads,
          min: 1,
          max: _maxThreads,
          onChanged: (v) => setState(() => _threads = v),
        ),
        _Stepper(
          label: t('الحد الأقصى للتزامن', 'Max concurrency'),
          hint: t('الطلبات التي تُخدم في الوقت نفسه', 'Requests served at the same time'),
          value: _concurrency,
          min: 1,
          max: 16,
          onChanged: (v) => setState(() => _concurrency = v),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: AppDropdown<String>(
            value: _priority,
            decoration: InputDecoration(labelText: t('الأولوية', 'Priority')),
            items: [
              for (final p in const ['interactive', 'batch', 'grading']) DropdownMenuItem(value: p, child: Text(hubPriorityLabel(p))),
            ],
            onChanged: (v) => setState(() => _priority = v ?? _priority),
          ),
        ),
        AppNumberField(controller: _ram, label: t('حد الذاكرة (ميغابايت، 0 = بلا حد)', 'RAM limit (MB, 0 = none)'), min: 0, step: 256),
        AppSpace.gapSm,
        AppNumberField(controller: _idle, label: t('التفريغ بعد الخمول (ثوانٍ، 0 = أبداً)', 'Unload when idle (seconds, 0 = never)'), min: 0, step: 30),
      ],
      buttons: [
        OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('إلغاء', 'Cancel'))),
        FilledButton(
          key: const ValueKey('limits_save'),
          onPressed: () => Navigator.of(context).pop(<String, dynamic>{
            'threads': _threads,
            'max_concurrency': _concurrency,
            'priority': _priority,
            'ram_mb': int.tryParse(_ram.text.trim()) ?? widget.limits.ramMb,
            'idle_unload_s': int.tryParse(_idle.text.trim()) ?? widget.limits.idleUnloadS,
          }),
          child: Text(t('حفظ', 'Save')),
        ),
      ],
    );
  }
}

/// Add a model and download it; pops with the body of `POST /api/v1/models` (`test_after_download`: the server runs the
/// health test when the download ends, this page open or not).
class AddModelSheet extends StatefulWidget {
  const AddModelSheet({super.key, this.role = 'generation', this.roles = kHubRoles, this.initialSource = 'registry', this.system, this.library = const [], this.name, this.lookup});

  /// The size and memory of a typed name the library does not know; null = not asked.
  final Future<({int sizeBytes, int ramMb})> Function(String name)? lookup;

  /// The server's free space, shown before the download.
  final HubSystem? system;

  /// The models the hub knows: the size and memory of a typed name that is among them.
  final List<HubModel> library;

  /// A name typed already.
  final String? name;

  final String role;

  /// registry | hf | ollama | url - the tab it opens on ("Add a model by name" opens on ollama).
  final String initialSource;
  final List<String> roles;

  @override
  State<AddModelSheet> createState() => _AddModelSheetState();
}

class _AddModelSheetState extends State<AddModelSheet> {
  late String _source = widget.initialSource;
  late String _role = widget.role;
  final _ref = TextEditingController();
  final _repo = TextEditingController();
  final _revision = TextEditingController();
  final _files = TextEditingController();
  late final _ollama = TextEditingController(text: widget.name ?? '');
  final _url = TextEditingController();
  final _sha = TextEditingController();
  final _name = TextEditingController();
  final _version = TextEditingController();
  final _prefix = TextEditingController();
  final _dim = TextEditingController();
  String? _problem;
  bool _test = true;
  Timer? _ask;
  ({int sizeBytes, int ramMb})? _found;
  String? _lookupProblem;

  /// Half a second after the last key: what the typed name would take.
  void _typed(String _) {
    _ask?.cancel();
    setState(() {
      _found = null;
      _lookupProblem = null;
    });
    final name = _ollama.text.trim();
    final lookup = widget.lookup;
    if (lookup == null || name.length < 2 || _match != null) return;
    _ask = Timer(const Duration(milliseconds: 500), () async {
      ({int sizeBytes, int ramMb})? found;
      String? problem;
      try {
        found = await lookup(name);
      } catch (e) {
        final f = HubFailure.from(e);
        // the names the library refuses are worth a line; anything else only leaves the size out
        problem = f.code == 'model_not_found' || f.code == 'bad_ollama_source' ? f.message : null;
      }
      if (!mounted || _ollama.text.trim() != name) return;
      setState(() {
        _found = found;
        _lookupProblem = problem;
      });
    });
  }

  /// The other sources are in sight (a registry entry, Hugging Face, a file).
  late bool _others = widget.initialSource != 'ollama';

  @override
  void dispose() {
    _ask?.cancel();
    for (final c in [_ref, _repo, _revision, _files, _ollama, _url, _sha, _name, _version, _prefix, _dim]) {
      c.dispose();
    }
    super.dispose();
  }

  /// "onnx/model_quantized.onnx model" per line → [{remote, role?}] (no role: the server names it after the file).
  static List<Map<String, String>> parseFiles(String text) => [
        for (final line in text.split('\n'))
          if (line.trim().isNotEmpty)
            {
              'remote': line.trim().split(RegExp(r'\s+')).first,
              if (line.trim().split(RegExp(r'\s+')).length > 1) 'role': line.trim().split(RegExp(r'\s+'))[1],
            },
      ];

  Map<String, dynamic>? _body() {
    String v(TextEditingController c) => c.text.trim();
    final meta = <String, dynamic>{
      if (_role == 'embedding' && v(_prefix).isNotEmpty) 'prefix': _prefix.text,
      if (_role == 'embedding' && int.tryParse(v(_dim)) != null) 'dim': int.parse(v(_dim)),
    };
    final extra = <String, dynamic>{if (v(_name).isNotEmpty) 'name': v(_name), if (v(_version).isNotEmpty) 'version': v(_version), if (meta.isNotEmpty) 'meta': meta};
    switch (_source) {
      case 'registry':
        if (v(_ref).isEmpty) return _fail(t('اكتب مرجع النموذج كما في السجل', 'Type the model’s registry ref'));
        return {'source': 'registry', 'role': _role, 'ref': v(_ref)};
      case 'hf':
        final files = parseFiles(_files.text);
        if (!v(_repo).contains('/') || v(_revision).isEmpty || files.isEmpty) {
          return _fail(t('المستودع (owner/name) والمراجعة (commit) والملفات مطلوبة', 'The repo (owner/name), the revision (a commit) and the files are needed'));
        }
        return {'source': 'hf', 'role': _role, 'repo': v(_repo), 'revision': v(_revision), 'files': files, ...extra};
      case 'ollama':
        if (v(_ollama).isEmpty) return _fail(t('اكتب اسم نموذج Ollama', 'Type the Ollama model name'));
        return {'source': 'ollama', 'role': _role, 'ollama_name': v(_ollama)};
      default:
        if (!v(_url).startsWith('https://') || !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(v(_sha))) {
          return _fail(t('رابط https وبصمة sha256 (64 حرفاً) مطلوبان', 'An https URL and its sha256 (64 hex characters) are needed'));
        }
        return {'source': 'url', 'role': _role, 'url': v(_url), 'sha256': v(_sha).toLowerCase(), ...extra};
    }
  }

  Map<String, dynamic>? _fail(String s) {
    setState(() => _problem = s);
    return null;
  }

  /// A model of the library with the typed name: its size and memory are known before it is downloaded.
  HubModel? get _match {
    final q = _ollama.text.trim().toLowerCase();
    if (_source != 'ollama' || q.isEmpty) return null;
    for (final m in widget.library) {
      if (m.name.toLowerCase() == q || m.ref.toLowerCase() == q || m.ref.toLowerCase() == 'ollama:$q') return m;
    }
    return null;
  }

  Widget _facts(BuildContext context) {
    final c = context.colors;
    final m = _match;
    final free = widget.system?.diskFreeMb;
    final size = m?.sizeBytes ?? (_source == 'ollama' ? _found?.sizeBytes : null) ?? 0;
    final ram = m?.ramMb ?? (_source == 'ollama' ? _found?.ramMb : null) ?? 0;
    final facts = <(String, String)>[
      if (size > 0) (t('الحجم المتوقع', 'Expected size'), hubBytes(size)),
      if (free != null) (t('المساحة المتاحة', 'Free space'), hubMb(free)),
      if (ram > 0) (t('الذاكرة المطلوبة', 'Memory needed'), hubMb(ram)),
    ];
    if (facts.isEmpty) return const SizedBox.shrink();
    final sky = c.kit.accent(AppAccent.sky);
    return Container(
      key: const ValueKey('add_model_facts'),
      margin: const EdgeInsets.only(bottom: AppSpace.sm),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.hair, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: sky.color.withValues(alpha: .25), width: AppBorder.strong),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [c.cardBg, Color.alphaBlend(sky.tint.withValues(alpha: .7), c.cardBg)],
        ),
        boxShadow: AppElevation.of(context, 1),
      ),
      child: Column(children: [
        for (final (i, f) in facts.indexed) ...[
          if (i > 0) AppSpace.gapXs,
          Row(children: [
            Expanded(child: Text(f.$1, style: AppType.meta(context))),
            AppSpace.gapSm,
            Text(f.$2, style: AppType.section(context)),
          ]),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final byName = _source == 'ollama';
    final roles = {for (final r in widget.roles) r: hubRoleName(r)};
    return SupSheet(
      fill: true,
      title: byName ? t('إضافة نموذج بالاسم', 'Add a model by name') : t('إضافة نموذج', 'Add a model'),
      subtitle: t('يُنزَّل في الخلفية وتستطيع متابعة عملك', 'It downloads in the background while you carry on'),
      footer: [
        AppButton.primary(
          key: const ValueKey('add_model_submit'),
          icon: Icons.download_rounded,
          label: t('تنزيل', 'Download'),
          onPressed: () {
            final b = _body();
            if (b != null) Navigator.of(context).pop({...b, if (_test) 'test_after_download': true});
          },
        ),
        AppButton.secondary(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(context).pop()),
      ],
      children: [
        if (byName) ...[
          AppField(
            controller: _ollama,
            label: t('اسم النموذج', 'Model name'),
            hint: 'qwen3:1.7b',
            ltr: true,
            helper: t('من مكتبة النماذج المفتوحة (Ollama)', 'From the open model library (Ollama)'),
            errorText: _lookupProblem,
            onChanged: _typed,
          ),
        ],
        if (_source == 'registry')
          AppField(controller: _ref, label: t('المرجع في السجل', 'Registry ref'), hint: 'qwen3-0.6b@int4-58ca03a', ltr: true),
        if (_source == 'hf') ...[
          AppField(controller: _repo, label: t('المستودع', 'Repository'), hint: 'owner/name', ltr: true),
          AppField(controller: _revision, label: t('المراجعة (commit)', 'Revision (commit)'), ltr: true),
          AppField(
            controller: _files,
            label: t('الملفات: ملف في كل سطر، ثم دوره اختياريًا', 'Files: one per line, then its role (optional)'),
            hint: 'onnx/model_quantized.onnx model\ntokenizer.json tokenizer',
            maxLines: 4,
            ltr: true,
          ),
          Text(t('الأحجام والبصمات تُقرأ من Hugging Face.', 'Sizes and checksums are read from Hugging Face.'), style: AppType.meta(context)),
          AppSpace.gapSm,
        ],
        if (_source == 'url') ...[
          AppField(controller: _url, label: t('رابط الملف (https)', 'File URL (https)'), hint: 'https://…/model.onnx', ltr: true),
          AppField(controller: _sha, label: 'sha256', ltr: true),
        ],
        AppPicker<String>(
          label: t('المهمة', 'Task'),
          value: _role,
          options: roles,
          onChanged: (v) => setState(() => _role = v ?? _role),
        ),
        if (_source == 'hf' || _source == 'url') ...[
          AppField(controller: _name, label: t('الاسم (اختياري)', 'Name (optional)'), ltr: true),
          AppField(controller: _version, label: t('الإصدار (اختياري)', 'Version (optional)'), ltr: true),
          if (_role == 'embedding') ...[
            AppField(controller: _prefix, label: t('بادئة الاستعلام (اختياري)', 'Query prefix (optional)'), hint: 'query: ', ltr: true),
            AppNumberField(controller: _dim, label: t('حجم المتجه (اختياري)', 'Vector size (optional)'), hint: '384', min: 0),
          ],
        ],
        _facts(context),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md - AppSpace.hair),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: c.divider, width: AppBorder.strong),
          ),
          child: SupSwitchRow(
            key: const ValueKey('add_model_test'),
            title: t('اختبار السلامة بعد التنزيل', 'Health test after the download'),
            subtitle: t('أسئلة بنتائج متوقعة قبل التفعيل', 'Questions with expected results, before it is activated'),
            value: _test,
            onChanged: (v) => setState(() => _test = v),
            last: true,
          ),
        ),
        if (_problem != null) ...[
          AppSpace.gapSm,
          Text(_problem!, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: c.kit.error.ink)),
        ],
        AppSpace.gapSm,
        if (!_others)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.ghost(
                key: const ValueKey('add_model_sources'), label: t('طرق أخرى للإضافة', 'Other ways to add'), onPressed: () => setState(() => _others = true)),
          )
        else
          Wrap(spacing: AppSpace.xs, children: [
            for (final s in const ['ollama', 'registry', 'hf', 'url'])
              AppChoiceChip(
                label: s == 'ollama' ? t('بالاسم', 'By name') : hubSourceLabel(s),
                selected: _source == s,
                onTap: () => setState(() {
                  _source = s;
                  _problem = null;
                }),
              ),
          ]),
      ],
    );
  }
}
