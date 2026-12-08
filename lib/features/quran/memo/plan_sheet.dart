// lib/features/quran/memo/plan_sheet.dart — start a memorising plan, or change one's daily goal (Stu2Quran `sheet=log`).
//
//   showQuranPlanSheet   POST / PUT /me/quran/plans; the saved plan, or null when the sheet was closed
//   QuranPlanForm        plain values (test/ui/hubs_quran_layout_test.dart)
//
// What a plan covers cannot change on the server: an edit shows it and changes the goal only. An error stays in the
// sheet with everything the student chose.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart' show latinDigits;
import 'package:flutter_education_app/core/plural.dart' show daysText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';

import 'plan_text.dart';

const List<String> kQuranPlanScopes = ['surah', 'pages', 'juz'];

/// The server's limit of a daily goal.
const int kQuranGoalMax = 50;

/// What the form hands over ([fromNo], [toNo], [scope] only count for a new plan).
typedef QuranPlanDraft = ({String scope, int fromNo, int toNo, int dailyGoal});

Future<QuranMemoPlan?> showQuranPlanSheet(BuildContext context, {required QuranSurahIndex index, required QuranHubApi api, QuranMemoPlan? plan}) =>
    showAppSheet<QuranMemoPlan>(
      context,
      (_) => QuranPlanForm(
        index: index,
        plan: plan,
        onSave: (d) => plan == null
            ? api.createPlan(scope: d.scope, fromNo: d.fromNo, toNo: d.toNo, dailyGoal: d.dailyGoal)
            : api.updatePlan(plan.id, dailyGoal: d.dailyGoal),
      ),
    );

class QuranPlanForm extends StatefulWidget {
  const QuranPlanForm({super.key, required this.index, required this.onSave, this.plan, this.initialScope = 'surah'});

  final QuranSurahIndex index;

  /// Null = a new plan.
  final QuranMemoPlan? plan;
  final String initialScope;

  /// Saves and answers the plan; what it throws is shown in the sheet.
  final Future<QuranMemoPlan> Function(QuranPlanDraft draft) onSave;

  @override
  State<QuranPlanForm> createState() => _QuranPlanFormState();
}

class _QuranPlanFormState extends State<QuranPlanForm> {
  late String _scope = widget.initialScope;

  // the short surahs at the end are where most people start
  int _fromSurah = 114, _toSurah = 114;
  int _fromJuz = 30, _toJuz = 30;
  late final _fromPage = TextEditingController(text: '${widget.index.pages}');
  late final _toPage = TextEditingController(text: '${widget.index.pages}');
  late final _goal = TextEditingController(text: '${widget.plan?.dailyGoal ?? 3}');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _fromPage.dispose();
    _toPage.dispose();
    _goal.dispose();
    super.dispose();
  }

  static int? _n(TextEditingController c) => int.tryParse(latinDigits(c.text.trim()));

  (int, int)? get _range => switch (_scope) {
        'pages' => switch ((_n(_fromPage), _n(_toPage))) { (final int a, final int b) => (a, b), _ => null },
        'juz' => (_fromJuz, _toJuz),
        _ => (_fromSurah, _toSurah),
      };

  String? _check() {
    if (widget.plan == null) {
      final r = _range, last = widget.index.pages;
      if (_scope == 'pages' && (r == null || r.$1 < 1 || r.$2 < 1 || r.$1 > last || r.$2 > last)) {
        return 'hub_q_page_range'.tr.replaceAll('{a}', appDigits('1')).replaceAll('{b}', appDigits('$last'));
      }
      if (r == null || r.$1 > r.$2) return 'hub_q_range_bad'.tr;
    }
    final g = _n(_goal);
    if (g == null || g < 1 || g > kQuranGoalMax) {
      return 'hub_q_goal_bad'.tr.replaceAll('{a}', appDigits('1')).replaceAll('{b}', appDigits('$kQuranGoalMax'));
    }
    return null;
  }

  /// "15 ayat, finished in 5 days": only for surahs, whose ayat the index counts.
  String? get _estimate {
    final g = _n(_goal);
    if (widget.plan != null || _scope != 'surah' || _fromSurah > _toSurah || g == null || g < 1 || g > kQuranGoalMax) return null;
    var ayat = 0;
    for (var s = _fromSurah; s <= _toSurah; s++) {
      final n = widget.index.surah(s)?.ayat ?? 0;
      if (n == 0) return null;
      ayat += n;
    }
    return 'hub_q_estimate'.tr.replaceAll('{a}', quranAyatText(ayat)).replaceAll('{d}', daysText((ayat / g).ceil()));
  }

  Future<void> _save() async {
    final bad = _check();
    if (bad != null) {
      setState(() => _error = bad);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = _range;
    try {
      final saved = await widget.onSave((scope: _scope, fromNo: r?.$1 ?? 1, toNo: r?.$2 ?? 1, dailyGoal: _n(_goal)!));
      if (mounted) Navigator.of(context).pop(saved);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = apiErrorText(ApiException.from(e));
      });
    }
  }

  void _changed(VoidCallback f) => setState(() {
        f();
        _error = null;
      });

  Widget _surah(String key, String label, int value, ValueChanged<int> set) => AppDropdown<int>(
        key: ValueKey(key),
        decoration: InputDecoration(labelText: label),
        value: value,
        items: [
          for (final s in widget.index.surahs)
            DropdownMenuItem(value: s.number, child: Text('${appDigits('${s.number}')}. ${s.name.text}', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => v == null ? null : _changed(() => set(v)),
      );

  Widget _juz(String key, String label, int value, ValueChanged<int> set) => AppDropdown<int>(
        key: ValueKey(key),
        decoration: InputDecoration(labelText: label),
        value: value,
        items: [
          for (var j = 1; j <= widget.index.juz; j++)
            DropdownMenuItem(value: j, child: Text('hub_q_juz_n'.tr.replaceAll('{n}', appDigits('$j')), overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => v == null ? null : _changed(() => set(v)),
      );

  // picking a start past the end moves the end with it
  List<Widget> _fields() => switch (_scope) {
        'pages' => [
            AppNumberField(
                key: const ValueKey('quran.plan.from.page'),
                controller: _fromPage,
                label: 'hub_q_from_page'.tr,
                min: 1,
                max: widget.index.pages,
                onChanged: (_) => _changed(() {})),
            const SizedBox(height: AppSpace.sm),
            AppNumberField(
                key: const ValueKey('quran.plan.to.page'),
                controller: _toPage,
                label: 'hub_q_to_page'.tr,
                min: 1,
                max: widget.index.pages,
                onChanged: (_) => _changed(() {})),
          ],
        'juz' => [
            _juz('quran.plan.from.juz', 'hub_q_from_juz'.tr, _fromJuz, (v) {
              _fromJuz = v;
              if (_toJuz < v) _toJuz = v;
            }),
            const SizedBox(height: AppSpace.sm),
            _juz('quran.plan.to.juz', 'hub_q_to_juz'.tr, _toJuz, (v) {
              _toJuz = v;
              if (_fromJuz > v) _fromJuz = v;
            }),
          ],
        _ => [
            _surah('quran.plan.from.surah', 'hub_q_from_surah'.tr, _fromSurah, (v) {
              _fromSurah = v;
              if (_toSurah < v) _toSurah = v;
            }),
            const SizedBox(height: AppSpace.sm),
            _surah('quran.plan.to.surah', 'hub_q_to_surah'.tr, _toSurah, (v) {
              _toSurah = v;
              if (_fromSurah > v) _fromSurah = v;
            }),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final plan = widget.plan, estimate = _estimate;
    return AppSheetContent(
      title: (plan == null ? 'hub_q_plan_new' : 'hub_q_plan_edit').tr,
      icon: Icons.event_available_rounded,
      footer: Row(children: [
        Expanded(
          child: AppButton.primary(
            key: const ValueKey('quran.plan.save'),
            label: (plan == null ? 'hub_q_start' : 'hub_q_save').tr,
            busy: _busy,
            expand: true,
            onPressed: _busy ? null : _save,
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        AppButton.secondary(label: 'hub_q_cancel'.tr, onPressed: _busy ? null : () => Navigator.of(context).maybePop()),
      ]),
      children: [
        if (plan == null) ...[
          AppFieldLabel('hub_q_plan_what'.tr),
          AppTabs(
            key: const ValueKey('quran.plan.scope'),
            expand: true,
            index: kQuranPlanScopes.indexOf(_scope).clamp(0, 2),
            onChanged: (i) => _changed(() => _scope = kQuranPlanScopes[i]),
            items: [for (final s in kQuranPlanScopes) AppTabItem('hub_q_scope_$s'.tr)],
          ),
          const SizedBox(height: AppSpace.md),
          ..._fields(),
        ] else ...[
          AppFieldLabel('hub_q_plan_covers'.tr),
          Text(quranPlanTitle(plan, quranNames(widget.index)), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
          const SizedBox(height: AppSpace.xxs),
          Text('hub_q_range_fixed'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
        const SizedBox(height: AppSpace.sm),
        AppNumberField(
          key: const ValueKey('quran.plan.goal'),
          controller: _goal,
          label: 'hub_q_goal'.tr,
          min: 1,
          max: kQuranGoalMax,
          onChanged: (_) => _changed(() {}),
        ),
        if (estimate != null) ...[
          const SizedBox(height: AppSpace.md),
          Container(
            key: const ValueKey('quran.plan.estimate'),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
            decoration: BoxDecoration(color: c.kit.ok.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
            child: Row(children: [
              Icon(Icons.flag_outlined, size: AppIconSize.md, color: c.kit.ok.ink),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(estimate, style: AppType.body(context).copyWith(color: c.kit.ok.ink))),
            ]),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: AppSpace.sm),
          Semantics(liveRegion: true, child: AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _error!)),
        ],
      ],
    );
  }
}
