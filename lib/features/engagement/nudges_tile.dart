// lib/features/engagement/nudges_tile.dart — "Reminders to come back and play" in the student's notification
// settings (V5 E4c, owner decision 9): GET /me/engagement once when the row is built, PUT on a flip (the switch moves
// at once and goes back with a notice when the server refuses). Kill switch engage.nudges hides the row.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/design/app_kit.dart';

import 'engagement_api.dart';

class EngagementNudgesTile extends StatefulWidget {
  const EngagementNudgesTile({super.key, this.api = const EngagementApi()});

  final EngagementApi api;

  @override
  State<EngagementNudgesTile> createState() => _EngagementNudgesTileState();
}

class _EngagementNudgesTileState extends State<EngagementNudgesTile> {
  bool _on = true, _busy = false;

  @override
  void initState() {
    super.initState();
    if (engageOff(kEngageNudgesKey)) return;
    widget.api.nudges().then((v) {
      if (mounted) setState(() => _on = v);
    }, onError: (_) {
      // the default (on) stays drawn; a flip still asks the server
    });
  }

  Future<void> _set(bool v) async {
    final was = _on;
    setState(() {
      _on = v;
      _busy = true;
    });
    try {
      final saved = await widget.api.setNudges(v);
      if (mounted) setState(() => _on = saved);
    } catch (e) {
      if (mounted) setState(() => _on = was);
      showAppNotice(appErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppSettingsTile(
        key: const ValueKey('v5.engage.nudges'),
        featureKey: kEngageNudgesKey,
        icon: Icons.sports_esports_rounded,
        label: 'v5_engage_nudges'.tr,
        subtitle: 'v5_engage_nudges_sub'.tr,
        trailing: AppSwitch(value: _on, onChanged: _busy ? null : _set, semanticLabel: 'v5_engage_nudges'.tr),
      );
}
