// lib/features/parent/parent_consent.dart — a parent's consent to link a child under the country's minor age
// (Learning Hub F3, CONTRACT §3, D-1311).
//   ParentConsentBody          the consent text (version [kConsentVersion]) and its checkbox; plain values
//   showParentConsentDialog    the sheet (Pa2Kids `screen=consent`): the box must be ticked before "I agree" works; true when agreed
//   ConsentNeededNotice        the line + "Give consent" button on a child card whose `needs_consent` is true
//   ConsentRequiredView        a child tab's whole-page state for 403 `consent_required` (plain values)
//   ParentConsentRequired      the same with its action: the dialog, then POST; `onGranted` reloads the tab
//   revokeParentConsentFlow    "Revoke consent" on a child card: GET (is there one?), the sheet (`screen=revoke`), DELETE
// The server answers 422 `consent_required` to a redeem without consent; `needs_consent` in /parent/children marks an
// already linked child. POST /parent/children/{id}/consent {accepted: true, text_version} records it for the latter.
// Phase 10 (D-1371): consent belongs to the parent-student pair; the child's games / Quran / grammar routes answer
// 403 `consent_required` without it, DELETE /parent/children/{id}/consent revokes it, and a student who unlinks a
// parent revokes that parent's consent.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_side_sheet.dart' show AppSheetMode, appSheetIsSide;
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/features/parent/pa_kit.dart';

/// The version of the consent text below; sent as `text_version`. Change it with the text.
const kConsentVersion = 'v1';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

String consentText() => _t(
      'أُقرّ بأنني ولي أمر هذا الطالب، وأن عمره أقل من السن القانونية في بلده، وأوافق على ربط حسابي بحسابه '
          'ليتمكن من متابعة حضوره ودرجاته وتقدّمه، وعلى معالجة بياناته لهذا الغرض فقط. يمكنني إلغاء الربط في أي وقت.',
      'I confirm that I am this student\'s parent or guardian, that the student is under the legal age in their '
          'country, and I agree to link my account to theirs so I can follow their attendance, grades and progress, '
          'and to the processing of their data for that purpose only. I can remove the link at any time.',
    );

class ParentConsentBody extends StatelessWidget {
  const ParentConsentBody({super.key, required this.accepted, required this.onChanged, this.childName});

  final bool accepted;
  final ValueChanged<bool> onChanged;
  final String? childName;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(consentText(), style: AppType.body(context)),
        AppSpace.gapSm,
        Semantics(
          checked: accepted,
          child: InkWell(
            key: const ValueKey('consent.box'),
            borderRadius: BorderRadius.circular(AppRadius.tile),
            onTap: () => onChanged(!accepted),
            child: Container(
              constraints: const BoxConstraints(minHeight: AppTouch.primary),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
              decoration: BoxDecoration(
                color: c.kit.well,
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: Border.all(color: accepted ? set.a : c.kit.line, width: AppBorder.strong),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: accepted,
                    activeColor: set.a,
                    semanticLabel: _t('أوافق على الإقرار اللي فوق', 'I agree to the statement above'),
                    onChanged: (v) => onChanged(v ?? false),
                  ),
                  Expanded(child: Text(_t('أقرّ وأوافق', 'I confirm and agree'), style: AppType.row(context).copyWith(fontWeight: FontWeight.w700))),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class ParentConsentSheet extends StatefulWidget {
  const ParentConsentSheet({required this.childName, this.grade});
  final String? childName;
  final String? grade;

  @override
  State<ParentConsentSheet> createState() => ParentConsentSheetState();
}

class ParentConsentSheetState extends State<ParentConsentSheet> {
  bool _on = false;

  @override
  Widget build(BuildContext context) {
    final name = widget.childName?.trim() ?? '';
    final sub = [
      if (name.isNotEmpty) _t('على متابعة $name', 'To follow $name'),
      if ((widget.grade ?? '').isNotEmpty) widget.grade!,
    ].join(_t('، ', ', '));
    return Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PaSheetHead(glyph: 'shieldplain', title: _t('موافقة ولي الأمر', 'Parent consent'), subtitle: sub),
          AppSpace.gapMd,
          ParentConsentBody(accepted: _on, onChanged: (v) => setState(() => _on = v)),
          AppSpace.gapMd,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppButton.primary(
              key: const ValueKey('consent.agree'),
              label: _t('أوافق', 'I agree'),
              onPressed: _on ? () => Navigator.of(context).pop(true) : null,
            ),
            AppButton.secondary(label: _t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(context).pop(false)),
          ]),
        ],
      ),
    );
  }
}

/// Pa2Kids: the consent is a small dialog on a wide window, a bottom sheet on a phone.
AppSheetMode _place(BuildContext context) => appSheetIsSide(context) ? AppSheetMode.dialog : AppSheetMode.bottom;

/// Ask for the consent (a sheet). True only when the box is ticked and "I agree" is pressed.
Future<bool> showParentConsentDialog(BuildContext context, {String? childName, String? grade}) async {
  final r = await showAppSheet<bool>(context, (_) => paRole(ParentConsentSheet(childName: childName, grade: grade)), mode: _place(context));
  return r == true;
}

/// A child card's "consent needed" notice (Pa2Kids `.pa-consent`): a dashed box in the grape tone, the shield and one
/// sentence, the action under it at the start.
class ConsentNeededNotice extends StatelessWidget {
  const ConsentNeededNotice({super.key, required this.onGive, this.busy = false, this.childName, this.gender});

  final VoidCallback onGive;
  final bool busy;

  /// The child's first name for the sentence; null = the generic sentence.
  final String? childName;

  /// `m` / `f` as /parent/children sends it; anything else = the sentence worded for both.
  final String? gender;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.accent(AppAccent.grape);
    final first = childName?.trim().split(' ').first ?? '';
    return CustomPaint(
      foregroundPainter: _DashedBox(tone.color, AppRadius.tile),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            KitLineIcon('shieldplain', size: AppIconSize.md, color: tone.ink),
            AppSpace.gapXs,
            Expanded(
              child: Text(
                first.isEmpty ? 'pa2_consent_notice_generic'.tr : paFmtKid('pa2_consent_notice', gender, {'name': first}),
                style: AppType.label(context).copyWith(color: tone.ink, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
          AppSpace.gapXs,
          AppButton.primary(
            key: const ValueKey('consent.give'),
            label: _t('أعطِ الموافقة', 'Give consent'),
            size: AppButtonSize.sm,
            busy: busy,
            onPressed: busy ? null : onGive,
          ),
        ]),
      ),
    );
  }
}

/// The dashed edge of the consent notice.
class _DashedBox extends CustomPainter {
  _DashedBox(this.color, this.radius);

  final Color color;
  final double radius;

  static const double _dash = 6, _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(AppBorder.strong / 2);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += _dash + _gap) {
        canvas.drawPath(m.extractPath(d, d + _dash), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBox old) => old.color != color || old.radius != radius;
}

/// True for the 403 `consent_required` a child's games / Quran / grammar route answers (D-1371).
bool isConsentRequired(Object e) {
  if (e is! ApiException) return false;
  return (e.code ?? e.detail['code']?.toString()) == 'consent_required';
}

/// A child tab's state when the server needs this parent's consent first (Pa2Kids `screen=locked`): why, and the
/// action that gives it.
class ConsentRequiredView extends StatelessWidget {
  const ConsentRequiredView({super.key, required this.onGive, this.childName, this.busy = false});

  final VoidCallback onGive;
  final String? childName;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final name = childName?.trim() ?? '';
    final first = name.split(' ').first;
    final c = context.colors;
    // `screen=locked`: one roomy card over the hero (PaChildTabPage)
    return paRole(AppCard(
      key: const ValueKey('consent.required'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.xxl - AppSpace.xxs),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppWidth.form.max),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
              AppIconBox(glyph: 'lock', size: AppDashSize.disc, tone: c.kit.accent(AppAccent.grape)),
              AppSpace.gapSm,
              Text('pa2_consent_need_title'.tr, textAlign: TextAlign.center, style: AppType.pageTitle(context)),
              AppSpace.gapXs,
              Text(
                first.isEmpty ? 'pa2_consent_need_body_generic'.tr : paFmt('pa2_consent_need_body', {'name': first}),
                textAlign: TextAlign.center,
                style: AppType.body(context).copyWith(color: c.textMedium),
              ),
              AppSpace.gapMd,
              AppButton.primary(label: _t('أعطِ الموافقة', 'Give consent'), busy: busy, onPressed: busy ? null : onGive),
            ]),
        ),
      ),
    ));
  }
}

/// POST /parent/children/{id}/consent. Throws [ApiException].
Future<void> grantParentConsent(int studentId, {ApiClient? api}) async {
  await (api ?? ApiClient()).post('/api/v1/parent/children/$studentId/consent',
      body: {'accepted': true, 'text_version': kConsentVersion});
}

/// [ConsentRequiredView] with its action: the consent dialog, then the POST; [onGranted] reloads the tab.
class ParentConsentRequired extends StatefulWidget {
  const ParentConsentRequired({super.key, required this.studentId, required this.onGranted, this.childName, this.api});

  final int studentId;
  final VoidCallback onGranted;
  final String? childName;
  final ApiClient? api;

  @override
  State<ParentConsentRequired> createState() => _ParentConsentRequiredState();
}

class _ParentConsentRequiredState extends State<ParentConsentRequired> {
  bool _busy = false;

  Future<void> _give() async {
    if (!await showParentConsentDialog(context, childName: widget.childName)) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await grantParentConsent(widget.studentId, api: widget.api);
      if (!mounted) return;
      showAppNotice(_t('سجّلنا موافقتك', 'Your consent was recorded'));
      widget.onGranted();
    } catch (e) {
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ConsentRequiredView(childName: widget.childName, busy: _busy, onGive: _give);
}

/// "Revoke consent" on a child card: reads the pair's consent first (an adult child or no consent: nothing to
/// revoke, said so), then asks in a sheet (Pa2Kids `screen=revoke`) and sends DELETE. True when a consent was revoked.
Future<bool> revokeParentConsentFlow(BuildContext context, int studentId, String childName, {ApiClient? api}) async {
  final client = api ?? ApiClient();
  try {
    final v = await client.get('/api/v1/parent/children/$studentId/consent');
    if (v is! Map || v['granted'] != true) {
      showAppNotice(_t('ما فيه موافقة مسجّلة منك لهذا الطالب', 'You have no recorded consent for this student'));
      return false;
    }
    if (!context.mounted) return false;
    final ok = await showAppSheet<bool>(context, (_) => paRole(ParentRevokeSheet(childName: childName)), mode: _place(context)) == true;
    if (!ok) return false;
    await client.delete('/api/v1/parent/children/$studentId/consent');
    showAppNotice(_t('سحبنا موافقتك', 'Your consent was revoked'));
    return true;
  } catch (e) {
    showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    return false;
  }
}

class ParentRevokeSheet extends StatelessWidget {
  const ParentRevokeSheet({required this.childName});
  final String childName;

  @override
  Widget build(BuildContext context) {
    final first = childName.split(' ').first;
    return Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppIconBox(icon: Icons.warning_amber_rounded, size: AppDashSize.avatarSm, tone: context.colors.kit.live),
        AppSpace.gapMd,
        Text(paFmt('pa2_revoke_title', {'name': first}), style: AppType.pageTitle(context)),
        AppSpace.gapXs,
        Text(
          paFmt('pa2_revoke_body', {'name': first}),
          style: AppType.body(context).copyWith(color: context.colors.textMedium),
        ),
        AppSpace.gapMd,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.danger(
            key: const ValueKey('consent.revoke.confirm'),
            label: _t('اسحب الموافقة', 'Withdraw consent'),
            dangerOutline: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          AppButton.secondary(label: _t('تراجع', 'Go back'), onPressed: () => Navigator.of(context).pop(false)),
        ]),
      ]),
    );
  }
}
