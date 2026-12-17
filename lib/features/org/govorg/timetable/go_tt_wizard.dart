// lib/features/org/govorg/timetable/go_tt_wizard.dart — the wizard «إعداد الجدول» (plan §4.2), only for the ONE central
// coordinator (`canEdit`). Three short steps, every field pre-filled: 1 the term and the options (odd / even weeks OFF),
// 2 the data check (GET /tt/versions/{v}/preflight: each line has ONE fix, and "can this fit at all?"), 3 the build
// (quick by default; «تحسين» for the CP-SAT improvement). Presentational: plain values in, callbacks out.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../../core/api_client.dart';
import '../../../admin/admin_common.dart' show t, asBool, asInt, asMap, asMapList, asStr;
import '../../org_providers.dart' show orgBase;
import 'go_tt_build.dart' show goTtS;

class GoTtPreflightLine {
  const GoTtPreflightLine({this.code = '', this.blocker = false, this.text = '', this.fixKind = '', this.courseId});

  factory GoTtPreflightLine.fromJson(Map<String, dynamic> j) => GoTtPreflightLine(
        code: asStr(j['code']),
        blocker: asStr(j['severity']) == 'blocker',
        text: t(asStr(j['text_ar']), asStr(j['text_en'])),
        fixKind: asStr(asMap(j['fix'])['kind']),
        courseId: asInt(asMap(j['fix'])['course_id']) == 0 ? null : asInt(asMap(j['fix'])['course_id']),
      );

  final String code;
  final bool blocker;
  final String text;

  /// The server's fix kind (`open_course`, `add_room`, `open_loads`, …): the page maps it to a screen.
  final String fixKind;

  /// The course the line is about (`open_course`): the group-size editor opens on it.
  final int? courseId;
}

class GoTtPreflight {
  const GoTtPreflight({this.lines = const [], this.ready = true});

  factory GoTtPreflight.fromJson(Map<String, dynamic> j) =>
      GoTtPreflight(lines: [for (final l in asMapList(j['lines'])) GoTtPreflightLine.fromJson(l)], ready: asBool(j['ready']));

  final List<GoTtPreflightLine> lines;
  final bool ready;
}

Future<GoTtPreflight> goTtPreflight(int orgId, int vid, {ApiClient? client}) async =>
    GoTtPreflight.fromJson(asMap(await (client ?? ApiClient()).get('$orgBase/orgs/$orgId/govorg/tt/versions/$vid/preflight')));

/// The wizard body. [step] 0..2; the page owns the state so the wizard can resume.
class GoTtWizard extends StatelessWidget {
  const GoTtWizard({
    super.key,
    required this.step,
    required this.onStep,
    required this.termName,
    required this.parity,
    required this.onParity,
    required this.preflight,
    required this.buildStep,
    this.onOpenFix,
  });

  final int step;
  final ValueChanged<int> onStep;
  final String termName;

  /// Odd / even weeks: OFF unless the coordinator turns it on.
  final bool parity;
  final ValueChanged<bool> onParity;
  final GoTtPreflight? preflight;

  /// Step 3's content (the page passes the build controls / a `GoTtBuildRunner`).
  final Widget buildStep;
  final ValueChanged<GoTtPreflightLine>? onOpenFix;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final titles = [
      goTtS('gov_tt_step_term', 'الفصل والخيارات', 'Term and options'),
      goTtS('gov_tt_step_check', 'فحص البيانات', 'Data check'),
      goTtS('gov_tt_step_build', 'البناء', 'Build'),
    ];
    final last = step >= titles.length - 1;
    final blocked = step == 1 && preflight != null && !preflight!.ready;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (var i = 0; i < titles.length; i++)
          AppStatusBadge(
            label: '${i + 1}. ${titles[i]}',
            tone: i == step ? AppTone.brand : (i < step ? AppTone.success : AppTone.neutral),
          ),
      ]),
      AppSpace.gapSm,
      if (step == 0) ...[
        Text(goTtS('gov_tt_term_line', 'الفصل: {t}', 'Term: {t}').replaceAll('{t}', termName), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
        AppSpace.gapXs,
        Text(goTtS('gov_tt_term_hint', 'كل شيء مُعبَّأ مسبقًا؛ لا تحتاج إلى كتابة شيء.', 'Everything is pre-filled; you need not type anything.'),
            style: AppType.body(context).copyWith(color: c.textMedium)),
        AppSpace.gapSm,
        AppSwitchTile(
          title: goTtS('gov_tt_parity', 'أسابيع فردية وزوجية', 'Odd and even weeks'),
          subtitle: goTtS('gov_tt_parity_hint', 'مغلق افتراضيًّا: كل لقاء يتكرر كل أسبوع.', 'Off by default: every meeting repeats weekly.'),
          value: parity,
          onChanged: onParity,
        ),
      ],
      if (step == 1) _check(context),
      if (step == 2) buildStep,
      AppSpace.gapMd,
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        if (step > 0) AppButton.secondary(label: goTtS('gov_tt_back', 'السابق', 'Back'), onPressed: () => onStep(step - 1)),
        if (!last) AppButton.primary(label: goTtS('gov_tt_next', 'التالي', 'Next'), onPressed: blocked ? null : () => onStep(step + 1)),
      ]),
    ]);
  }

  Widget _check(BuildContext context) {
    final c = context.colors;
    final p = preflight;
    if (p == null) return const SizedBox(height: AppSpace.xxxl * 2, child: AppListSkeleton(items: 2, withAvatar: false));
    if (p.lines.isEmpty) {
      return AppBanner(icon: Icons.check_circle_outline, text: goTtS('gov_tt_check_ok', 'البيانات كاملة. يمكنك بناء الجدول.', 'The data is complete. You can build the timetable.'), color: c.success);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final l in p.lines)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: AppBanner(
            icon: l.blocker ? Icons.block : Icons.warning_amber_rounded,
            text: l.text,
            color: l.blocker ? c.danger : c.warning,
            action: onOpenFix == null || l.fixKind.isEmpty ? null : AppButton.ghost(label: goTtS('gov_tt_open_fix', 'عالج', 'Fix'), onPressed: () => onOpenFix!(l)),
          ),
        ),
    ]);
  }
}
