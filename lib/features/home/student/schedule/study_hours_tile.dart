// The Profile row "Study hours a day" (home v2): the budget of the home's day card, kept on the account
// (`planner.daily_minutes` of /me/home, written by PATCH /me/ui-prefs) and on this device (DayPlanStore).
// Students only: the server sends the `planner` block to nobody else, and without it the row is not drawn.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/design/app_settings.dart';
import 'package:flutter_education_app/design/app_settings_drill.dart' show AppSettingsVisibility;

import 'day_card.dart' show planHoursText;
import 'day_plan_data.dart';
import 'day_planner.dart';

class StudyHoursTile extends StatefulWidget implements AppSettingsVisibility {
  const StudyHoursTile({super.key, required this.userKey});

  /// The signed-in user's id: the device store's key (DeviceDayPlanStore).
  final String userKey;

  static bool get available =>
      MeHomeService.instance.home?.raw['planner'] is Map && !AppConfig.disableList.contains('student_home.day_plan');

  @override
  bool get visibleNow => available;

  @override
  State<StudyHoursTile> createState() => _StudyHoursTileState();
}

class _StudyHoursTileState extends State<StudyHoursTile> {
  int _minutes = kPlanDefaultBudget;
  DayPlanPrefs _prefs = const DayPlanPrefs();

  DayPlanStore get _store => DeviceDayPlanStore(widget.userKey);

  @override
  void initState() {
    super.initState();
    final planner = MeHomeService.instance.home?.raw['planner'];
    final server = planner is Map && planner['daily_minutes'] is num ? (planner['daily_minutes'] as num).round() : null;
    if (server != null) _minutes = server;
    _store.load().then((p) {
      if (!mounted) return;
      setState(() {
        _prefs = p;
        if (p.dirty || server == null) _minutes = p.budget;
      });
    });
  }

  Future<void> _pick() async {
    final picked = await showAppPickSheet<int>(
      context,
      title: 'hv2_pick_hours'.tr,
      options: {for (final m in kPlanBudgetChoices) m: planHoursText(m)},
      current: _minutes,
    );
    if (picked == null || picked == _minutes || !mounted) return;
    setState(() => _minutes = picked);
    var ok = false;
    try {
      ok = await pushPlanBudget(picked);
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
    _prefs = _prefs.copyWith(budget: picked, dirty: !ok);
    await _store.save(_prefs);
    if (ok) MeHomeService.instance.refresh(); // the home's day card plans with the new budget
  }

  @override
  Widget build(BuildContext context) {
    if (!StudyHoursTile.available) return const SizedBox.shrink();
    return AppSettingsTile(
      key: const ValueKey('profile.study_hours'),
      featureKey: 'student_home.day_plan',
      icon: Icons.schedule_rounded,
      label: 'hv2_pick_hours'.tr,
      subtitle: planHoursText(_minutes),
      keywords: 'study hours plan day schedule ساعات المذاكرة الخطة اليوم الجدول',
      onTap: _pick,
    );
  }
}
