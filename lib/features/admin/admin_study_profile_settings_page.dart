// lib/features/admin/admin_study_profile_settings_page.dart
//
// SUPER ADMIN: a personal student's study data (D-794), the reference's SupPlatform `tab=study`. Three settings, one
// Save (the sticky "unsaved changes" bar):
//   • the sign-up's study step (stage + grade) for new students — on / off
//   • the home's dismissible "Complete your study profile" card — on / off
//   • which optional fields become required (track where it applies · school · governorate · date of birth ·
//     parent phone); stage + grade are always required
// GET / PUT /api/v1/admin/study-profile/settings; the same values reach the sign-up through GET /auth/policy.
//
// StudySettingsForm is the form: alone it is the AdminStudyProfileSettingsPage, with `embedded: true` the Study tab
// of the General settings page. StudyProfileSection is the "Study" block of a student in the users page's detail
// (GET /admin/users/{id}).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_model.dart';

import 'admin_common.dart' show ErrorRetry, KeyValue, Section, t;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_d.dart';

class AdminStudyProfileSettingsPage extends StatelessWidget {
  const AdminStudyProfileSettingsPage({super.key, this.api});

  final StudyProfileApi? api;

  @override
  Widget build(BuildContext context) => StudySettingsForm(api: api);
}

/// The study settings form. [embedded]: the body only (a tab of another page) with its own unsaved-changes guard.
class StudySettingsForm extends StatefulWidget {
  const StudySettingsForm({super.key, this.api, this.embedded = false});

  final StudyProfileApi? api;
  final bool embedded;

  @override
  State<StudySettingsForm> createState() => _StudySettingsFormState();
}

class _StudySettingsFormState extends State<StudySettingsForm> {
  late final StudyProfileApi _api = widget.api ?? StudyProfileApi();
  StudySettings? _saved;
  StudySettings _value = const StudySettings();
  String? _error;
  bool _saving = false;
  DateTime? _loadedAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = await _api.loadSettings();
      if (!mounted) return;
      setState(() {
        _saved = s;
        _value = s;
        _loadedAt = DateTime.now();
      });
    } catch (e) {
      if (mounted) setState(() => _error = studyErrorText(e));
    }
  }

  int get _changes {
    final s = _saved;
    if (s == null) return 0;
    return [
      s.signupStep != _value.signupStep,
      s.homePrompt != _value.homePrompt,
      s.required.join(',') != _value.required.join(','),
    ].where((x) => x).length;
  }

  bool get _dirty => _changes > 0;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final s = await _api.saveSettings(_value);
      if (!mounted) return;
      setState(() {
        _saved = s;
        _value = s;
      });
      showAppNotice(t('حُفظت الإعدادات', 'Settings saved'));
    } catch (e) {
      if (mounted) showAppNotice(studyErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toggleRequired(String f) {
    final set = {..._value.required};
    set.contains(f) ? set.remove(f) : set.add(f);
    setState(() => _value = _value.copyWith(required: [for (final k in kStudyOptionalFields) if (set.contains(k)) k]));
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_saved == null) {
      body = _error != null ? ErrorRetry(message: _error!, onRetry: _load) : const AppListSkeleton(items: 3);
    } else {
      body = SupSaveDock(
        bar: _dirty
            ? SupSaveBar(
                key: const ValueKey('study_settings.save'),
                count: _changes,
                busy: _saving,
                onUndo: () => setState(() => _value = _saved!),
                onSave: _saving ? null : _save,
              )
            : null,
        child: ListView(padding: SupPage.bodyPadding(context, fab: true, edge: widget.embedded), children: [
          SupGrid(children: [
            SupPanel(title: 'a2d_study_card'.tr, gap: 0, children: [
              SupSwitchRow(
                key: const ValueKey('study_settings.step'),
                title: t('خطوة الدراسة عند التسجيل', 'Study step at sign-up'),
                subtitle: 'a2d_study_step_d'.tr,
                value: _value.signupStep,
                onChanged: (v) => setState(() => _value = _value.copyWith(signupStep: v)),
              ),
              SupSwitchRow(
                key: const ValueKey('study_settings.prompt'),
                title: 'a2d_study_prompt'.tr,
                subtitle: 'a2d_study_prompt_d'.tr,
                value: _value.homePrompt,
                last: true,
                onChanged: (v) => setState(() => _value = _value.copyWith(homePrompt: v)),
              ),
            ]),
            SupPanel(title: t('الحقول المطلوبة', 'Required fields'), children: [
              Wrap(spacing: AppSpace.xs, children: [
                AppChoiceChip(label: 'a2d_always'.tr.replaceAll('{f}', studyFieldLabel('stage')), selected: true),
                AppChoiceChip(label: 'a2d_always'.tr.replaceAll('{f}', studyFieldLabel('grade')), selected: true),
                for (final f in kStudyOptionalFields)
                  AppChoiceChip(
                    key: ValueKey('study_settings.req.$f'),
                    label: studyFieldLabel(f),
                    selected: _value.required.contains(f),
                    onTap: () => _toggleRequired(f),
                  ),
              ]),
              Text(
                t('الشعبة تُطلب فقط في الصفين الثاني والثالث الثانوي.',
                    'The track is asked only in secondary 2 and 3.'),
                style: AppType.meta(context),
              ),
            ]),
          ]),
        ]),
      );
    }
    if (widget.embedded) return AppUnsavedGuard(dirty: _dirty, child: body);
    return SupPage(
      kicker: 'a2_platform_kicker'.tr,
      headline: 'a2_study_head'.tr,
      width: AppWidth.content,
      title: t('بيانات الدراسة للطلاب', 'Student study details'),
      onRefresh: _saving ? null : _load,
      updatedAt: _loadedAt,
      dirty: _dirty,
      body: body,
    );
  }
}

/// A student's study data in the admin user detail (plain values).
class StudyProfileSection extends StatelessWidget {
  const StudyProfileSection({super.key, required this.profile});

  final StudyProfile profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return Section(
      title: t('الدراسة', 'Study'),
      child: Column(children: [
        KeyValue(studyFieldLabel('grade'), p.summary.isEmpty ? '—' : p.summary),
        if (p.schoolName != null) KeyValue(studyFieldLabel('school_name'), p.schoolName!),
        if (p.governorate != null)
          KeyValue(studyFieldLabel('governorate'),
              p.governorate == 'other' ? (p.city ?? studyGovernorateLabel('other')) : studyGovernorateLabel(p.governorate!)),
        if (p.parentPhone != null) KeyValue(studyFieldLabel('parent_phone'), phoneText(p.parentPhone!)),
      ]),
    );
  }
}
