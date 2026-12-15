// lib/features/profile/private/religion_sheet.dart — the consent text in full, then the choice (hubs U4). A copy of the
// sign-up's terms sheet (register_screen.dart): read to the end → "I agree" → the values, none of them marked.
//
//   showReligionSheet(context)                    the sign-up: answers what was picked, nothing is sent
//   showReligionSheet(context, onSave: …)         the profile: the sheet saves and closes when the server said yes
//
// The value is in this widget and in the answer only (rules: features/hubs/private_religion.dart).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_gate.dart' show gateWide;
import 'package:flutter_education_app/features/auth/auth_widgets.dart' show AuthButton, AuthGhostButton, AuthSheetClose, authReduceMotion;
import 'package:flutter_education_app/features/hubs/private_religion.dart';
import 'package:flutter_education_app/utils/widget/app_loading_indicator.dart';

/// What was picked and the text that was agreed to. It has no `toString` that tells the value.
class ReligionPick {
  const ReligionPick(this.value, this.consent);

  final String value;
  final ReligionConsent consent;

  String get label => consent.labels[value]?.text ?? '';
}

/// [agreedVersion]: the text the person already agreed to; while it is still the current one the sheet opens on the
/// values. Null = closed or declined: nothing was saved.
Future<ReligionPick?> showReligionSheet(
  BuildContext context, {
  ReligionApi? api,
  String? current,
  String? agreedVersion,
  Future<void> Function(ReligionPick pick)? onSave,
}) =>
    showAppSideSheet<ReligionPick>(
      context,
      builder: (_) => ReligionSheet(api: api, current: current, agreedVersion: agreedVersion, onSave: onSave),
    );

class ReligionSheet extends StatefulWidget {
  const ReligionSheet({super.key, this.api, this.current, this.agreedVersion, this.onSave});

  final ReligionApi? api;
  final String? current, agreedVersion;
  final Future<void> Function(ReligionPick pick)? onSave;

  @override
  State<ReligionSheet> createState() => _ReligionSheetState();
}

class _ReligionSheetState extends State<ReligionSheet> {
  late final ReligionApi _api = widget.api ?? ReligionApi();
  final _scroll = ScrollController();
  ReligionConsent? _consent;
  String? _error;
  late String? _agreed = widget.agreedVersion;
  late String? _value = widget.current;
  bool _read = false, _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _consent = null;
      _error = null;
      _read = false;
    });
    try {
      final c = await _api.consent();
      if (!mounted) return;
      // without a text there is nothing to agree to
      final usable = c.version.isNotEmpty && c.values.isNotEmpty && c.points.isNotEmpty;
      setState(() => usable ? _consent = c : _error = 'hub_rel_no_text'.tr);
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorText(ApiException.from(e)));
    }
  }

  bool get _choosing => _consent != null && _agreed == _consent!.version;

  /// Read = the end of the text was on screen (at once when it fits).
  bool _onScroll(ScrollMetrics m) {
    if (!_read && !_choosing && m.axis == Axis.vertical && m.extentAfter <= AppTouch.min) setState(() => _read = true);
    return false;
  }

  void _toEnd() => _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: authReduceMotion(context) ? const Duration(milliseconds: 1) : AppMotion.of(context).slow,
        curve: AppMotion.emphasized,
      );

  Future<void> _done() async {
    final pick = ReligionPick(_value!, _consent!);
    final save = widget.onSave;
    if (save == null) {
      Navigator.pop(context, pick);
      return;
    }
    setState(() => _saving = true);
    try {
      await save(pick);
      if (mounted) Navigator.pop(context, pick);
    } catch (e) {
      final err = ApiException.from(e);
      showAppNotice(apiErrorText(err), error: true);
      if (!mounted) return;
      // the text changed meanwhile: the new one is shown before anything is saved
      if (err.code == 'consent_outdated' || err.code == 'consent_required') {
        _agreed = null;
        await _load();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = gateWide(context);
    final consent = _consent;
    final title = _choosing ? 'hub_rel_pick_title'.tr : consent?.title.text ?? 'hub_rel_label'.tr;
    return Directionality(
      textDirection: pageDirection,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: wide ? double.infinity : MediaQuery.sizeOf(context).height * 0.88),
        child: Column(mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.ml, AppSpace.sm, AppSpace.sm, AppSpace.xs),
            child: Row(children: [
              Expanded(child: Semantics(header: true, child: Text(title, style: AppType.heading(context, optical: 19, sans: 18)))),
              AuthSheetClose(onTap: () => Navigator.pop(context)),
            ]),
          ),
          Divider(color: c.kit.line, height: AppBorder.hairline, thickness: AppBorder.hairline),
          Flexible(
            fit: wide ? FlexFit.tight : FlexFit.loose,
            child: consent == null ? _waiting() : (_choosing ? _values(consent) : _text(consent)),
          ),
          if (consent != null) _bar(consent),
        ]),
      ),
    );
  }

  Widget _waiting() => Center(
        heightFactor: 1.4,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.ml),
          child: _error == null
              ? const AppLoadingIndicator()
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, textAlign: TextAlign.center, style: AppType.body(context)),
                  const SizedBox(height: AppSpace.md),
                  AppButton.secondary(key: const ValueKey('religion.reload'), label: 'retry'.tr, icon: Icons.refresh_rounded, onPressed: _load),
                ]),
        ),
      );

  Widget _text(ReligionConsent k) {
    final c = context.colors;
    final area = AppAreaScope.of(context);
    Widget row(Widget mark, String text) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.md),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: AppTouch.min - AppSpace.xs,
              height: AppTouch.min - AppSpace.xs,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: area.tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
              child: mark,
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(text, style: AppType.body(context).copyWith(color: c.textMedium, height: 1.7))),
          ]),
        );
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _onScroll(n.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _onScroll(n.metrics),
        child: SingleChildScrollView(
          key: const ValueKey('religion.consent'),
          controller: _scroll,
          padding: const EdgeInsets.all(AppSpace.ml),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (k.intro.text.isNotEmpty) Text(k.intro.text, style: AppType.bodyStrong(context).copyWith(height: 1.7)),
            if (k.law.text.isNotEmpty) row(Icon(Icons.gavel_rounded, size: AppIconSize.md, color: area.ink), k.law.text),
            for (final (i, p) in k.points.indexed)
              row(ExcludeSemantics(child: Text(appDigits('${i + 1}'), style: AppType.tileTitle(context).copyWith(color: area.ink))), p.text),
          ]),
        ),
      ),
    );
  }

  Widget _values(ReligionConsent k) => SingleChildScrollView(
        key: const ValueKey('religion.values'),
        padding: const EdgeInsets.all(AppSpace.ml),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('hub_rel_pick_sub'.tr, style: AppType.body(context)),
          const SizedBox(height: AppSpace.md),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final v in k.values)
              if ((k.labels[v]?.text ?? '').isNotEmpty)
                AppChoiceChip(
                  key: ValueKey('religion.value.$v'),
                  label: k.labels[v]!.text,
                  selected: _value == v,
                  onTap: _saving ? null : () => setState(() => _value = v),
                ),
          ]),
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.link(
              key: const ValueKey('religion.reread'),
              label: 'hub_rel_read_again'.tr,
              size: AppButtonSize.sm,
              onPressed: _saving ? null : () => setState(() => _agreed = null),
            ),
          ),
        ]),
      );

  Widget _bar(ReligionConsent k) {
    final c = context.colors;
    final Widget main;
    if (_choosing) {
      main = AuthButton(
        key: const ValueKey('religion.save'),
        label: widget.onSave == null ? 'hub_rel_done'.tr : 'save'.tr,
        loading: _saving,
        enabled: _value != null && _value != widget.current,
        onPressed: _done,
      );
    } else if (_read) {
      main = AuthButton(
        key: const ValueKey('religion.agree'),
        label: 'hub_rel_agree'.tr,
        onPressed: () => setState(() => _agreed = k.version),
      );
    } else {
      main = AuthGhostButton(
        key: const ValueKey('religion.to_end'),
        icon: Icons.keyboard_double_arrow_down_rounded,
        label: 'terms_jump_to_end'.tr,
        onPressed: _toEnd,
      );
    }
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpace.ml, AppSpace.sm, AppSpace.ml, AppSpace.sm + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // what the button agrees to, in the server's words and in full: a button cuts its label to one line.
        // Its room is kept from the start, so the bar does not grow over the last line of the text
        if (!_choosing && k.accept.text.isNotEmpty) ...[
          Visibility(
            visible: _read,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: Text(k.accept.text, key: const ValueKey('religion.accept'), textAlign: TextAlign.center, style: AppType.bodyStrong(context)),
          ),
          const SizedBox(height: AppSpace.xs),
        ],
        main,
        const SizedBox(height: AppSpace.xs),
        AuthGhostButton(
          key: const ValueKey('religion.decline'),
          label: _choosing || k.decline.text.isEmpty ? 'cancel'.tr : k.decline.text,
          onPressed: _saving ? null : () => Navigator.pop(context),
        ),
      ]),
    );
  }
}
