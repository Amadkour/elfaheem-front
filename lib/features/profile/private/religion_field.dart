// lib/features/profile/private/religion_field.dart — the optional, private religion field (hubs U4).
//
//   ReligionField     plain values: nothing added → "Add"; added → the choice, "Change" and one tap to delete it. The
//                     sign-up's study step draws it as it is
//   ReligionSection   the student's own card on Profile › Study details: loads, saves and withdraws
//   ReligionWithdrawTile   More > Account and security: deletes a saved choice. NO kill switch hides it (agreeing can be
//                     switched off, taking it back cannot); it draws nothing when nothing is saved
//
// Rules (features/hubs/private_religion.dart): the value is in the widget's memory only. Nothing is drawn for
// `asked: false`, the kill switch `profile.religion`, "view as", an older server, or before the server answered (the
// withdraw row ignores the first two).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/hubs/private_religion.dart';
import 'package:flutter_education_app/utils/widget/view_as_state.dart';

import 'quran_settings_page.dart' show quranHubChanged;
import 'religion_sheet.dart';

class ReligionField extends StatelessWidget {
  const ReligionField({
    super.key,
    required this.filled,
    this.valueLabel = '',
    required this.onEdit,
    required this.onRemove,
    this.removeLabel = '',
    this.busy = false,
  });

  final bool filled;

  /// The choice in words; empty = "saved" (its words did not load).
  final String valueLabel;
  final VoidCallback onEdit, onRemove;

  /// The server's words for withdrawing.
  final String removeLabel;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppFieldLabel('hub_rel_label'.tr),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.lock_outline_rounded, size: AppIconSize.sm, color: c.textMedium),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text('hub_rel_hint'.tr, style: AppType.meta(context).copyWith(color: c.textMedium))),
      ]),
      const SizedBox(height: AppSpace.sm),
      if (filled) ...[
        Text(valueLabel.isEmpty ? 'hub_rel_saved'.tr : valueLabel, key: const ValueKey('religion.value'), style: AppType.bodyStrong(context)),
        const SizedBox(height: AppSpace.sm),
      ],
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppButton.secondary(
          key: const ValueKey('religion.edit'),
          label: filled ? 'hub_rel_change'.tr : 'hub_rel_add'.tr,
          icon: filled ? Icons.edit_outlined : Icons.add_rounded,
          size: AppButtonSize.sm,
          onPressed: busy ? null : onEdit,
        ),
        if (filled)
          // the server's own words about withdrawing: they wrap (an AppButton cuts its label to one line)
          OutlinedButton.icon(
            key: const ValueKey('religion.remove'),
            onPressed: busy ? null : onRemove,
            icon: const Icon(Icons.delete_outline_rounded, size: AppIconSize.sm),
            label: Text(removeLabel.isEmpty ? 'hub_rel_remove'.tr : removeLabel),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(AppTouch.min, AppTouch.min),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
              shape: const StadiumBorder(),
              side: BorderSide(color: c.kit.line, width: AppBorder.strong),
              backgroundColor: c.cardBg,
              foregroundColor: AppAreaScope.of(context).ink,
              textStyle: AppType.label(context).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
      ]),
    ]);
  }
}

class ReligionSection extends StatefulWidget {
  const ReligionSection({super.key, this.api, this.padding = EdgeInsets.zero});

  final ReligionApi? api;

  /// Around the card, only while there is one.
  final EdgeInsetsGeometry padding;

  @override
  State<ReligionSection> createState() => _ReligionSectionState();
}

class _ReligionSectionState extends State<ReligionSection> {
  late final ReligionApi _api = widget.api ?? ReligionApi();
  ReligionChoice? _choice;

  /// The words of the choice and of the withdrawal.
  ReligionConsent? _consent;
  bool _failed = false, _busy = false;

  bool get _hidden => religionOff() || ViewAsState.active;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_hidden) return;
    if (_failed) setState(() => _failed = false);
    try {
      final c = await _api.load();
      if (!mounted) return;
      setState(() => _choice = c);
      if (c.asked && c.value != null) await _loadWords();
    } catch (e) {
      // refused (another role, switched off) or unknown to an older server: there is no field
      if (mounted && isTransportFailure(e)) setState(() => _failed = true);
    }
  }

  Future<void> _loadWords() async {
    try {
      final k = await _api.consent();
      if (mounted) setState(() => _consent = k);
    } catch (_) {} // the field then says "saved" and the delete button uses the app's own words
  }

  Future<void> _edit() async {
    if (offlineBlocked()) return;
    final had = _choice;
    await showReligionSheet(
      context,
      api: _api,
      current: had?.value,
      agreedVersion: had?.consentGiven,
      onSave: (pick) async {
        final saved = await _api.save(pick.value, consentVersion: pick.consent.version);
        if (saved.quranHubSwitchedOn) quranHubChanged();
        if (!mounted) return;
        setState(() {
          _choice = saved;
          _consent = pick.consent;
        });
        showAppNotice(saved.quranHubSwitchedOn ? 'hub_rel_saved_hub'.tr : 'hub_rel_saved_ok'.tr);
      },
    );
  }

  /// One tap: withdrawing is no harder than agreeing.
  Future<void> _withdraw() async {
    if (offlineBlocked()) return;
    setState(() => _busy = true);
    try {
      final c = await _api.withdraw();
      if (mounted) setState(() => _choice = c);
      showAppNotice('hub_rel_removed'.tr);
    } catch (e) {
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hidden) return const SizedBox.shrink();
    final c = _choice;
    final Widget child;
    if (_failed) {
      child = Row(children: [
        Expanded(child: Text('hub_rel_failed'.tr, style: AppType.body(context))),
        const SizedBox(width: AppSpace.sm),
        AppButton.secondary(key: const ValueKey('religion.retry'), label: 'retry'.tr, size: AppButtonSize.sm, onPressed: _load),
      ]);
    } else if (c == null || !c.asked || c.values.isEmpty) {
      return const SizedBox.shrink();
    } else {
      child = ReligionField(
        filled: c.value != null,
        valueLabel: _consent?.labels[c.value]?.text ?? '',
        removeLabel: _consent?.withdraw.text ?? '',
        busy: _busy,
        onEdit: _edit,
        onRemove: _withdraw,
      );
    }
    return Padding(
      padding: widget.padding,
      child: AppCard(key: const ValueKey('religion.card'), padding: const EdgeInsets.all(AppSpace.lg), child: child),
    );
  }
}

class ReligionWithdrawTile extends StatefulWidget {
  const ReligionWithdrawTile({super.key, this.api});

  final ReligionApi? api;

  @override
  State<ReligionWithdrawTile> createState() => _ReligionWithdrawTileState();
}

class _ReligionWithdrawTileState extends State<ReligionWithdrawTile> {
  late final ReligionApi _api = widget.api ?? ReligionApi();

  /// Only whether something is saved: the row never needs the value.
  bool _saved = false, _failed = false, _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (ViewAsState.active) return;
    if (_failed) setState(() => _failed = false);
    try {
      final c = await _api.load();
      if (mounted) setState(() => _saved = c.value != null);
    } catch (e) {
      // refused (another role) or unknown to an older server: nothing to delete here; anything else can be tried again
      final code = ApiException.from(e).statusCode;
      if (mounted && code != 401 && code != 403 && code != 404) setState(() => _failed = true);
    }
  }

  Future<void> _withdraw() async {
    if (_busy || offlineBlocked()) return;
    final ok = await appConfirm(context, message: 'hub_rel_remove_ask'.tr, confirmLabel: 'delete'.tr);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final c = await _api.withdraw();
      if (mounted) setState(() => _saved = c.value != null);
      showAppNotice('hub_rel_removed'.tr);
    } catch (e) {
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ViewAsState.active) return const SizedBox.shrink();
    if (_failed) {
      return AppSettingsTile(
        key: const ValueKey('religion.withdraw.retry'),
        icon: Icons.refresh_rounded,
        label: 'hub_rel_failed'.tr,
        subtitle: 'retry'.tr,
        onTap: _load,
      );
    }
    if (!_saved) return const SizedBox.shrink();
    return AppSettingsTile(
      key: const ValueKey('religion.withdraw'),
      icon: Icons.delete_outline_rounded,
      label: 'hub_rel_remove'.tr,
      subtitle: 'hub_rel_label'.tr,
      onTap: _busy ? null : _withdraw,
    );
  }
}
