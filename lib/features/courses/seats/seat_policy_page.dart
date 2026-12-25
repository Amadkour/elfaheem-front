// lib/features/courses/seats/seat_policy_page.dart — More › Settings › Accepting requests (D-2910): for each way the
// teacher teaches (in person at the centre · in person by agreement with the student · online) "my approval" or
// "accept automatically". Auto = a student's request is accepted at once (while a paid seat is free) and goes straight
// to payment; approval = it waits in the teacher's requests. Each choice is saved when it is made
// (PUT /me/teacher/seat-policy), so the page has no button.
//
//   SeatPolicyTile   the row of the More page (kill switch `courses.seat_requests`)
//   SeatPolicyPage   loads and saves
//   SeatPolicyView   the three cards from plain values (what the layout harness draws)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_settings_drill.dart' show AppSettingsVisibility;
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// The modes in the order the owner named them.
const kSeatPolicyModes = ['in_person', 'home', 'online'];

class SeatPolicyTile extends StatelessWidget implements AppSettingsVisibility {
  const SeatPolicyTile({super.key});

  @override
  bool get visibleNow => !seatRequestsOff();

  @override
  Widget build(BuildContext context) => AppSettingsTile(
        key: const ValueKey('profile.seat_policy'),
        featureKey: kSeatRequestsFeature,
        icon: Icons.how_to_reg_rounded,
        label: 'bkr_policy_title'.tr,
        subtitle: 'bkr_policy_entry_sub'.tr,
        keywords: 'booking requests accept approve automatic seats قبول طلبات حجز تلقائي موافقة',
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SeatPolicyPage())),
      );
}

class SeatPolicyPage extends StatefulWidget {
  const SeatPolicyPage({super.key, this.api});

  final SeatsApi? api;

  @override
  State<SeatPolicyPage> createState() => _SeatPolicyPageState();
}

class _SeatPolicyPageState extends State<SeatPolicyPage> {
  late final SeatsApi _api = widget.api ?? SeatsApi();
  Map<String, String>? _policy;
  Object? _error;
  String? _saving;

  /// The modes the teacher set himself (the server's `explicit`); a mode shown on its default is not one of them,
  /// so a tap on the value shown still stores it (D-2938: the package form's approval starts on stored modes only).
  Set<String> _explicit = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final p = await _api.policy();
      if (mounted) {
        setState(() {
          _policy = p;
          _explicit = {...?_api.lastExplicit};
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _set(String mode, String value) async {
    if (_saving != null || (_policy?[mode] == value && _explicit.contains(mode))) return;
    final before = _policy;
    setState(() {
      _saving = mode;
      _policy = {...?_policy, mode: value};
    });
    try {
      final p = await _api.setPolicy(mode, value);
      if (mounted) {
        setState(() {
          _policy = p;
          _explicit = {..._explicit, mode, ...?_api.lastExplicit};
        });
      }
      showAppNotice('bkr_policy_saved'.tr);
    } catch (e) {
      if (mounted) setState(() => _policy = before);
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    }
    if (mounted) setState(() => _saving = null);
  }

  @override
  Widget build(BuildContext context) {
    final p = _policy;
    return BasePage(
      key: const ValueKey(kSeatRequestsFeature),
      appBar: AppHeader(title: 'bkr_policy_title'.tr),
      width: AppWidth.form,
      child: ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
        if (p == null && _error != null)
          AppErrorState(message: apiErrorText(ApiException.from(_error!)), onRetry: _load)
        else if (p == null)
          const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero)
        else
          SeatPolicyView(policy: p, saving: _saving, onChanged: _set),
      ]),
    );
  }
}

/// The three cards. [saving]: the mode being saved (its choice is locked until the answer).
class SeatPolicyView extends StatelessWidget {
  const SeatPolicyView({super.key, required this.policy, required this.onChanged, this.saving});

  final Map<String, String> policy;
  final void Function(String mode, String value) onChanged;
  final String? saving;

  static String _label(String mode) => switch (mode) {
        'in_person' => 'bkr_policy_center'.tr,
        'home' => 'bkr_policy_home'.tr,
        _ => 'bkr_policy_online'.tr,
      };

  static IconData _icon(String mode) => switch (mode) {
        'in_person' => Icons.storefront_outlined,
        'home' => Icons.handshake_outlined,
        _ => Icons.videocam_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('bkr_policy_sub'.tr, style: AppType.body(context)),
      const SizedBox(height: AppSpace.xs),
      // D-2938: the policy is the default of a new package's «أوافق على كل طالب قبل الدفع»
      Text('pko_policy_default_note'.tr, key: const ValueKey('seat_policy.default_note'), style: AppType.meta(context)),
      const SizedBox(height: AppSpace.md),
      for (final m in kSeatPolicyModes) ...[
        AppCard(
          key: ValueKey('seat_policy.$m'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              ExcludeSemantics(child: Icon(_icon(m), size: AppIconSize.md, color: c.primary)),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text(_label(m), style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: AppSpace.sm),
            AppTabs(
              key: ValueKey('seat_policy.$m.choice'),
              expand: true,
              items: [AppTabItem('bkr_policy_approve'.tr), AppTabItem('bkr_policy_auto'.tr)],
              index: policy[m] == 'auto' ? 1 : 0,
              onChanged: saving != null ? (_) {} : (i) => onChanged(m, i == 1 ? 'auto' : 'approve'),
            ),
            const SizedBox(height: AppSpace.xs),
            Text((policy[m] == 'auto' ? 'bkr_policy_auto_sub' : 'bkr_policy_approve_sub').tr, style: AppType.meta(context)),
          ]),
        ),
        const SizedBox(height: AppSpace.sm),
      ],
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(child: Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: c.textMedium)),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text('bkr_policy_paid_note'.tr, style: AppType.meta(context))),
      ]),
    ]);
  }
}
