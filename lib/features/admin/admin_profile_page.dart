// lib/features/admin/admin_profile_page.dart
//
// The signed-in admin's own account (reference AdmHome account 004, SupAccount account 106). Every field is
// editable EXCEPT the e-mail, which only the super-admin can change (the field is read-only for a normal admin and
// the server must reject an e-mail change from them too).
//
//   hero   the avatar (tap: change it), the name, the role and two-step chips, the e-mail and the last sign-in,
//          "Change photo"; the super admin also sees four figures (devices, recovery codes, admin since, sign-ins)
//   main   personal details, contact, password, then Save (with "no changes yet" / "unsaved changes")
//   side   two-step verification (status, recovery codes left, the way to AdminMfaPage), where you are signed in
//          (GET /api/v1/auth/me/sessions), preferences (language, dark mode); as the web shell's "My account" tab
//          ([asTab]) the account's other settings follow (adminSettingsGroups)
//
// The profile PICTURE works exactly like the normal user's: picked from the gallery or the camera, cropped with the
// app-wide cropper, held by ProfileProvider and uploaded with ProfileProvider.uploadImage() on Save (same endpoint
// as students / teachers); "Remove picture" (D-880) deletes a stored one at once.
//
// Text fields use GET / PUT /api/v1/admin/me (admin_panel.py). The server rejects an e-mail change from anyone who
// is not a super-admin.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_area.dart' show AppAreaScope;
import 'package:flutter_education_app/design/app_badges.dart';
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/design/app_image_cropper.dart';
import 'package:flutter_education_app/design/app_inputs.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_icons.dart' show DirIcons;
import 'package:flutter_education_app/design/kit_line_icons.dart' show KitLineIcon;
import 'package:flutter_education_app/core/course_access.dart' show parseUtc;
import 'package:flutter_education_app/design/app_kit.dart' show AppHeroStat, AppRoleAccent, AppListSkeleton, AppSettingsTile, AppSheetContent, AppWidth, appConfirm, showAppSheet;
import 'package:flutter_education_app/design/app_language_switch.dart' show AppLanguageSegmented, switchAppLanguage;
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/design/app_shell_nav.dart' show AppShellNav;
import 'package:flutter_education_app/design/calendar_entry.dart' show calendarEntryFeatureKey, openMyCalendar;
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/design/app_side_sheet.dart';
import 'package:flutter_education_app/design/app_states.dart' show AppErrorState, appErrorMessage;
import 'package:flutter_education_app/design/app_switch.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/auth/mfa.dart' show MfaStatus, RemoteMfaApi;
import 'package:flutter_education_app/features/profile/legal/legal_links.dart' show openLegalPage;
import 'package:flutter_education_app/features/profile/profile_provider.dart';
import 'package:flutter_education_app/utils/helpers.dart';
import 'package:flutter_education_app/utils/widget/editable_image.dart' show ImageSheetChoice, ImageSourceSheet;
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'adm_kit.dart' show admRole;
import 'admin_common.dart';
import 'admin_mfa_page.dart' show AdminMfaPage;
import 'admin_more_page.dart' show adminLogoutBox, adminSettingsGroups;
import 'package:flutter_education_app/design/app_more_grid.dart' show moreTilesOn;
import 'package:flutter_education_app/design/app_settings_drill.dart' show AppSettingsCategoryList, openSettingsCategory;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_e.dart' show SupBox, SupFields, SupGlyph, SupRow, SupStatusPill;
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/design/app_names.dart';

class _ProfileApi {
  static const me = '/api/v1/admin/me';
  static const sessions = '/api/v1/auth/me/sessions';
  static const others = '/api/v1/auth/me/sessions/others';
}

class AdminProfilePage extends StatefulWidget {
  const AdminProfilePage({super.key, this.asTab = false, this.mfaStatus});

  /// The web shell's "My account" tab: no Back, and the account's other settings follow the preferences.
  final bool asTab;

  /// For tests: the two-step status (else it is asked from the server).
  final Future<MfaStatus> Function()? mfaStatus;

  @override
  State<AdminProfilePage> createState() => _AdminProfilePageState();
}

class _AdminProfilePageState extends State<AdminProfilePage> {
  final _api = ApiClient();
  final _form = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _country = TextEditingController();
  final _dob = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  late final List<TextEditingController> _all = [_name, _email, _phone, _country, _dob, _password, _confirm];

  Map<String, dynamic> _original = {};
  bool _loading = true;
  bool _failed = false;
  bool _saving = false;
  String? _error;

  /// Two-step status; null while unknown (not loaded, or the request failed).
  MfaStatus? _mfa;

  /// The signed-in devices; null while unknown.
  List<Map<String, dynamic>>? _sessions;
  bool _sessionsFailed = false;

  /// The server can end the other sessions (`can_end_others` of the sessions answer).
  bool _canEndOthers = false, _ending = false;

  /// The server can end ONE session (`can_end_one`): each other device gets its own sign-out.
  bool _canEndOne = false;

  bool get _isSuper => isSuperNow(context);

  @override
  void initState() {
    super.initState();
    for (final c in _all) {
      c.addListener(_onChanged);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProfileProvider>().initData(context.read<MyAuthProvider>().currentUser);
    });
    _load();
    _loadSecurity();
  }

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load({bool quiet = false}) async {
    if (!mounted) return;
    setState(() {
      _loading = !quiet;
      _failed = false;
    });
    try {
      var data = asMap(await _api.get(_ProfileApi.me));
      // the page may have been closed while the request was in flight: the controllers are disposed then
      if (!mounted) return;
      if (data['user'] is Map) data = asMap(data['user']);
      _original = data;
      _name.text = asStr(data['name']);
      _email.text = asStr(data['gmail']);
      _phone.text = asStr(data['phone']);
      _country.text = asStr(data['country']);
      _dob.text = _dateOnly(asStrOrNull(data['dob']));
    } catch (e) {
      if (!mounted) return;
      _failed = true;
      _error = appErrorMessage(e);
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  /// The two-step status and the devices: each on its own, a failure shows only in its card.
  Future<void> _loadSecurity() async {
    try {
      final s = await (widget.mfaStatus ?? RemoteMfaApi().status)();
      if (mounted) setState(() => _mfa = s);
    } catch (_) {/* the card says it could not tell */}
    try {
      final raw = await _api.get(_ProfileApi.sessions);
      final items = raw is Map ? raw['items'] : raw;
      if (!mounted) return;
      setState(() {
        _sessions = [for (final r in (items is List ? items : const [])) if (r is Map) asMap(r)];
        _sessionsFailed = false;
        _canEndOthers = raw is Map && raw['can_end_others'] == true;
        _canEndOne = raw is Map && raw['can_end_one'] == true;
      });
    } catch (_) {
      if (mounted) setState(() => _sessionsFailed = true);
    }
  }

  String _dateOnly(String? iso) {
    final d = DateTime.tryParse(iso ?? '');
    if (d == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(_dob.text) ?? DateTime(now.year - 25);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1940),
      lastDate: now,
    );
    if (picked != null) _dob.text = _dateOnly(picked.toIso8601String());
  }

  // ── Picture ───────────────────────────────────────────────────────────────
  /// Gallery / camera / remove (the app's picture sheet), then the cropper; uploaded on Save like before.
  Future<void> _changePhoto() async {
    final p = context.read<ProfileProvider>();
    final hasPicture = p.imageByte != null || p.imageUrl.isNotEmpty;
    final choice = await showAppSideSheet<ImageSheetChoice>(context,
        builder: (_) => ImageSourceSheet(canRemove: hasPicture));
    if (choice == null || !mounted) return;
    if (choice == ImageSheetChoice.remove) {
      final ok = await appConfirm(context,
          message: 'avatar_remove_confirm'.tr, danger: true, confirmLabel: 'a2_acc_remove'.tr);
      if (ok && mounted) await _removePhoto();
      return;
    }
    final x = await ImagePicker().pickImage(
      source: choice == ImageSheetChoice.camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2400, // the cropper decides the final size
      maxHeight: 2400,
      imageQuality: 92,
    );
    if (x == null || !mounted) return;
    final cropped = await showAppImageCropper(context, await x.readAsBytes());
    if (cropped == null || !mounted) return;
    await p.changeImage(XFile.fromData(cropped, name: 'photo.png', mimeType: 'image/png'));
    if (mounted) setState(() {});
  }

  /// Remove picture (D-880): a stored one is deleted at once, the account saved for every avatar.
  Future<void> _removePhoto() async {
    final p = context.read<ProfileProvider>();
    final auth = context.read<MyAuthProvider>();
    try {
      final updated = await p.removeImage();
      if (updated != null) await auth.saveUserLocally(updated);
      showAppNotice('avatar_removed'.tr);
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
    if (mounted) setState(() {});
  }

  // ── What changed? ─────────────────────────────────────────────────────────
  /// Only the text fields that differ from what the server returned.
  Map<String, dynamic> _changedFields() {
    final body = <String, dynamic>{};
    void put(String key, String value, String original) {
      if (value.trim() != original.trim()) {
        body[key] = value.trim().isEmpty ? null : value.trim();
      }
    }

    put('name', _name.text, asStr(_original['name']));
    put('phone', _phone.text, asStr(_original['phone']));
    put('country', _country.text, asStr(_original['country']));
    put('dob', _dob.text, _dateOnly(asStrOrNull(_original['dob'])));
    // Only the super-admin may change the e-mail.
    if (_isSuper && _email.text.trim() != asStr(_original['gmail']).trim()) {
      body['gmail'] = _email.text.trim();
    }
    if (_password.text.isNotEmpty) body['password'] = _password.text;
    return body;
  }

  bool get _hasNewImage => context.read<ProfileProvider>().imageByte != null;

  bool get _dirty => !_loading && !_failed && (_changedFields().isNotEmpty || _hasNewImage);

  // ── Save ──────────────────────────────────────────────────────────────────
  /// [only] 'info' leaves a typed password alone, 'password' leaves the other fields alone (the super admin's two
  /// cards have a button each).
  Future<void> _save({String? only}) async {
    if (_saving) return;
    if (!_form.currentState!.validate()) return;

    final p = context.read<ProfileProvider>();
    final auth = context.read<MyAuthProvider>();
    final body = _changedFields();
    if (only == 'info') body.remove('password');
    if (only == 'password') body.removeWhere((k, _) => k != 'password');
    final hasImage = only != 'password' && p.imageByte != null;

    if (body.isEmpty && !hasImage) {
      toast('admin_nothing_to_update'.tr);
      return;
    }

    setState(() => _saving = true);
    try {
      // 1. Picture first (same call the normal user's edit screen makes).
      if (only != 'password' && p.imageFile != null) {
        final updated = await p.uploadImage();
        if (updated != null) {
          await auth.saveUserLocally(updated);
          p.initData(auth.currentUser);
        }
      }

      // 2. Text fields.
      if (body.isNotEmpty) {
        await _api.put(_ProfileApi.me, body: body);
        if (!mounted) return; // closed meanwhile: the controllers are disposed
        if (only != 'info') {
          _password.clear();
          _confirm.clear();
        }
        if (only != 'password') await _load(quiet: true);
      }
      toast('admin_profile_saved'.tr);
    } catch (e) {
      toast(ApiException.from(e).message, error: true);
    }
    if (!mounted) return;
    setState(() => _saving = false);
  }

  Future<void> _openMfa() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminMfaPage()));
    if (mounted) _loadSecurity();
  }

  // ── UI ────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProfileProvider>();
    final dirty = _dirty;
    final ready = !_loading && !_failed;
    final name = _name.text.trim().isEmpty ? p.name.trim() : _name.text.trim();
    final superRole = _original.isEmpty ? _isSuper : asStr(_original['role']) == 'super-admin';
    final last = DateTime.tryParse(asStr(_original['last_login']));
    final since = DateTime.tryParse(asStr(_original['created_at']));
    final mfa = _mfa;
    final avg = _original['avg_session_minutes'];

    Widget body;
    if (_loading) {
      body = const AppListSkeleton();
    } else if (_failed) {
      body = AppErrorState(message: _error, onRetry: _load);
    } else {
      body = LayoutBuilder(builder: (context, box) {
        final two = box.maxWidth >= AppWidth.form.max + AppSpace.xxl * 4;
        final main = [_personalCard(two), _contactCard(), _passwordCard(two, dirty)];
        final side = [
          _mfaCard(),
          _devicesCard(),
          _prefsCard(),
          if (widget.asTab) ..._tabSettings(),
        ];
        List<Widget> spaced(List<Widget> xs) => [
              for (var i = 0; i < xs.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.md), xs[i]],
            ];
        return SingleChildScrollView(
          primary: true,
          padding: SupPage.bodyPadding(context),
          child: Form(
            key: _form,
            child: superRole
                ? _superCards(box.maxWidth, dirty)
                : two
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      flex: 3,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(main)),
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      flex: 2,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(side)),
                    ),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced([...main, ...side])),
          ),
        );
      });
    }

    final line = [
      if (_email.text.trim().isNotEmpty) _email.text.trim(),
      if (last != null) 'a2_acc_last_login'.tr.replaceAll('{t}', AppTime.friendly(last)),
    ].join(t('، ', ', '));

    return SupPage(
      role: admRole(context),
      title: 'admin_my_account'.tr,
      showBack: !widget.asTab,
      kicker: superRole ? 'a2_account_kicker'.tr : null,
      headline: name.isEmpty ? 'a2_account_head'.tr : name,
      line: line.isEmpty || superRole ? null : line,
      ride: true,
      dirty: dirty,
      onRefresh: () async {
        await _load();
        await _loadSecurity();
      },
      leading: AdminHeroAvatar(gold: superRole, name: name, bytes: p.imageByte, url: p.imageUrl, onTap: _changePhoto),
      titleTag: ready && !superRole ? AdminHeroTag('admin_role_admin'.tr) : null,
      chips: [
        if (ready && superRole) _SuperPill('admin_role_super_admin'.tr),
        // an admin's own card says it (the reference)
        if (superRole && mfa != null && mfa.enabled) SupStatusPill(label: 'a2_acc_mfa_on'.tr),
        if (superRole && mfa != null && !mfa.enabled && mfa.allowed) SupStatusPill(label: 'a2_acc_mfa_off'.tr, ok: false),
      ],
      actions: [
        // the super admin's hero is the person alone (the reference): the avatar itself changes the photo
        if (!superRole)
          AppButton.onHero(
            key: const ValueKey('profile_photo'),
            label: 'a2_acc_change_photo'.tr,
            glyph: 'uploadup',
            size: AppButtonSize.sm,
            onPressed: _changePhoto,
          ),
      ],
      stats: !superRole || !ready
          ? const []
          : [
              AppHeroStat(value: _sessions == null ? '—' : appNumber(_sessions!.length), label: 'a2_acc_st_devices'.tr),
              AppHeroStat(
                  value: mfa == null || !mfa.enabled ? '—' : appNumber(mfa.recoveryCodesLeft), label: 'a2_acc_st_codes'.tr),
              // the average length of a visit when the server measures it, else how often they signed in
              if (avg is num)
                AppHeroStat(value: t('${appNumber(avg.round())} د', '${appNumber(avg.round())} min'), label: t('متوسط الجلسة', 'Average session'))
              else
                AppHeroStat(value: appNumber(asInt(_original['login_times'])), label: 'a2_acc_st_logins'.tr),
              AppHeroStat(value: since == null ? '—' : appDigits('${since.year}'), label: 'a2_acc_st_since'.tr),
            ],
      body: body,
    );
  }

  // ── the super admin's account (the reference's SupAccount): four cards, two to a row on a wide window ──

  Widget _superCards(double width, bool dirty) {
    final c = context.colors;
    final changed = _changedFields();
    final info = _hasNewImage || changed.keys.any((k) => k != 'password');
    const gap = SizedBox(height: AppSpace.md);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _cards(width, _infoCard(info), _securityCard(changed.containsKey('password'))),
      gap,
      _cards(width, _sessionsCard(), _choicesCard()),
      gap,
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
        AppButton.secondary(label: 'legal_group_title'.tr, size: AppButtonSize.sm, onPressed: _legal),
        if (!moreTilesOn || !widget.asTab)
        ParentComponent(
          featureKey: 'profile.logout',
          child: AppButton.danger(
            key: const ValueKey('profile_logout'),
            label: 'logout'.tr,
            icon: DirIcons.logout,
            size: AppButtonSize.sm,
            dangerOutline: true,
            onPressed: _logout,
          ),
        ),
      ]),
      if (widget.asTab)
        for (final g in _tabSettings()) ...[gap, g],
      SizedBox(height: AppSpace.sm, child: ColoredBox(color: c.cardBg.withValues(alpha: 0))),
    ]);
  }

  /// Two cards beside each other (equal heights are left to their content: the fields measure themselves).
  Widget _cards(double width, Widget a, Widget b) => width < AppWidth.strip * 1.5
      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: AppSpace.md), b])
      : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: AppSpace.md), Expanded(child: b)]);

  Widget _labelled(String label, Widget field) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppFieldLabel(label),
        field,
      ]);

  Widget _infoCard(bool dirty) {
    final dob = DateTime.tryParse(_dob.text);
    return SupBox(title: t('المعلومات الشخصية', 'Personal details'), children: [
      SupFields(cols: 2, [
        _labelled(
          'name_label'.tr,
          TextFormField(
            controller: _name,
            style: appFieldTextStyle(context),
            decoration: appFieldDecoration(context),
            validator: (v) => (v == null || v.trim().length < 2) ? 'admin_name_is_required'.tr : null,
          ),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AppEmailField(controller: _email, label: 'admin_email'.tr, enabled: _isSuper),
          Text(t('المشرف العام وحده يستطيع تغيير بريده', 'Only the super admin can change their e-mail'), style: AppType.meta(context)),
        ]),
        AppPhoneField(controller: _phone, label: 'admin_phone'.tr),
        _labelled(
          'dob_label'.tr,
          InkWell(
            key: const ValueKey('profile_dob'),
            onTap: _pickDob,
            borderRadius: AppRadius.controlAll,
            child: InputDecorator(
              isEmpty: dob == null,
              decoration: appFieldDecoration(context, hint: '—'),
              child: dob == null ? null : Text(AppTime.wall(dob, pattern: 'd MMMM y'), style: appFieldTextStyle(context)),
            ),
          ),
        ),
        _labelled(
          'admin_country_code'.tr,
          TextFormField(controller: _country, textDirection: TextDirection.ltr, style: appFieldTextStyle(context), decoration: appFieldDecoration(context)),
        ),
      ]),
      AppSpace.gapMd,
      AppButton.primary(
        key: const ValueKey('profile_save'),
        label: 'save_changes'.tr,
        icon: Icons.check_rounded,
        expand: true,
        size: AppButtonSize.sm,
        busy: _saving,
        onPressed: dirty ? () => _save(only: 'info') : null,
      ),
    ]);
  }

  Widget _securityCard(bool typed) {
    final c = context.colors;
    final s = _mfa;
    final on = s != null && s.enabled;
    final at = s?.confirmedAt;
    final codes = s == null
        ? ''
        : countText(s.recoveryCodesLeft,
            ar1: 'بقي رمز استرداد واحد',
            ar2: 'بقي رمزا استرداد',
            arFew: 'بقيت {n} رموز استرداد',
            arMany: 'بقي {n} رمز استرداد',
            ar0: 'لم يبق أي رمز استرداد',
            en1: '1 recovery code left',
            en: '{n} recovery codes left',
            en0: 'No recovery codes left');
    final line = s == null
        ? 'a2_acc_mfa_unknown'.tr
        : on
            ? [if (at != null) '${t('منذ', 'Since')} ${AppTime.date(at)}', codes].join(t('، ', ', '))
            : 'a2_acc_mfa_off_d'.tr;
    return SupBox(title: t('الأمان', 'Security'), children: [
      Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.kit.line, width: AppBorder.strong),
        ),
        child: Row(children: [
          SupGlyph(Icons.shield_outlined, tone: on ? AppTone.success : AppTone.warning),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(
                  s == null
                      ? 'a2_acc_mfa'.tr
                      : on
                          ? t('التحقق بخطوتين مفعّل', 'Two-step verification is on')
                          : t('التحقق بخطوتين متوقف', 'Two-step verification is off'),
                  style: AppType.bodyStrong(context)),
              Text(line, style: AppType.meta(context)),
            ]),
          ),
        ]),
      ),
      AppSpace.gapSm,
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
        if (on || s == null) ...[
          // the codes are shown once, when they are made: the page says how many are left and makes new ones
          AppButton.secondary(
            key: const ValueKey('profile_mfa'),
            label: t('إدارة التحقق', 'Manage'),
            icon: Icons.key_rounded,
            size: AppButtonSize.sm,
            onPressed: _openMfa,
          ),
          if (on)
            AppButton.secondary(label: t('رموز جديدة', 'New codes'), icon: Icons.autorenew_rounded, size: AppButtonSize.sm, onPressed: _openMfa),
        ] else
          AppButton.primary(
            key: const ValueKey('profile_mfa'),
            label: 'a2_acc_mfa_turn_on'.tr,
            icon: Icons.shield_rounded,
            size: AppButtonSize.sm,
            onPressed: _openMfa,
          ),
      ]),
      Divider(height: AppSpace.xl + AppSpace.xs, color: c.kit.line),
      SupFields(cols: 2, [
        AppPasswordField(controller: _password, label: t('كلمة مرور جديدة', 'New password'), required: false),
        AppPasswordField(controller: _confirm, label: t('تأكيدها', 'Confirm it'), mustMatch: _password, required: false),
      ]),
      AppSpace.gapSm,
      AppButton.secondary(
        key: const ValueKey('profile_password'),
        label: t('تغيير كلمة المرور', 'Change the password'),
        size: AppButtonSize.sm,
        expand: true,
        onPressed: typed && !_saving ? () => _save(only: 'password') : null,
      ),
    ]);
  }

  Widget _sessionsCard() {
    final rows = _sessions;
    final others = rows != null && rows.length > 1;
    return SupBox(title: t('الأجهزة والجلسات', 'Devices and sessions'), children: [
      if (rows == null)
        _sessionsFailed ? Text('a2_acc_devices_failed'.tr, style: AppType.meta(context)) : const SizedBox(height: AppTouch.min * 2, child: AppListSkeleton(items: 2))
      else if (rows.isEmpty)
        Text('a2_acc_devices_none'.tr, style: AppType.meta(context))
      else
        for (final (i, r) in rows.take(5).indexed)
          SupRow(last: i == rows.length - 1 && !others, children: [
            Expanded(child: _DeviceRow(row: r, here: _isHere(r))),
          ]),
      // only on a server that can end the other sessions
      if (others && _canEndOthers) ...[
        AppSpace.gapSm,
        AppButton.danger(
          key: const ValueKey('profile_others'),
          label: t('تسجيل الخروج من الأجهزة الأخرى', 'Sign out of the other devices'),
          icon: DirIcons.logout,
          size: AppButtonSize.sm,
          dangerOutline: true,
          expand: true,
          busy: _ending,
          onPressed: _endOthers,
        ),
      ],
    ]);
  }

  Widget _choicesCard() {
    final p = context.watch<ProfileProvider>();
    Widget row(IconData icon, String title, String value, VoidCallback onTap, {bool last = false, Key? key}) => SupRow(
          key: key,
          last: last,
          onTap: onTap,
          children: [
            Padding(padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs), child: SupGlyph(icon)),
            Expanded(child: Text(title, style: AppType.bodyStrong(context))),
            if (value.isNotEmpty) Text(value, maxLines: 1, style: AppType.meta(context)),
            Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: context.colors.textDark),
          ],
        );
    final ar = AppConfig.lang == 'ar';
    final calendar = !AppConfig.disableList.contains(calendarEntryFeatureKey);
    return SupBox(title: 'a2_acc_prefs'.tr, children: [
      row(Icons.translate_rounded, 'a2_acc_language'.tr, ar ? 'العربية' : 'English', () => switchAppLanguage(context, ar ? 'en' : 'ar'),
          key: const ValueKey('profile_lang')),
      row(Icons.dark_mode_outlined, 'dark_mode'.tr, p.darkMode ? t('مفعّل', 'On') : t('متوقف', 'Off'), () => p.changeMode(!p.darkMode),
          key: const ValueKey('profile_dark')),
      row(Icons.notifications_none_rounded, t('الإشعارات', 'Notifications'), t('الوارد', 'Inbox'), () => AppShellNav.navigatorFor(context).pushNamed('/notifications'),
          last: !calendar),
      if (calendar) row(Icons.calendar_today_outlined, 'my_calendar'.tr, '', () => openMyCalendar(context), last: true),
    ]);
  }

  bool _isHere(Map<String, dynamic> r) => r['current'] == true;

  Future<void> _endOne(Map<String, dynamic> r) async {
    final ok = await appConfirm(context,
        danger: true,
        confirmLabel: t('تسجيل الخروج منه', 'Sign it out'),
        message: t('يخرج حسابك من «${_DeviceRow.describe(asStr(r['user_agent'])).$1}». تحتاج إلى تسجيل الدخول من جديد عليه.',
            'Your account is signed out of "${_DeviceRow.describe(asStr(r['user_agent'])).$1}". It must sign in again.'));
    if (!ok || !mounted) return;
    try {
      await _api.delete('${_ProfileApi.sessions}/${Uri.encodeComponent('${r['id']}')}');
      await _loadSecurity();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  Future<void> _endOthers() async {
    final ok = await appConfirm(
      context,
      danger: true,
      confirmLabel: t('تسجيل الخروج منها', 'Sign them out'),
      message: t('يخرج حسابك من كل جهاز غير هذا الجهاز. تحتاج إلى تسجيل الدخول من جديد عليها.', 'Your account is signed out everywhere but here. Those devices must sign in again.'),
    );
    if (!ok || !mounted) return;
    setState(() => _ending = true);
    try {
      await _api.delete(_ProfileApi.others);
      showAppNotice(t('سُجّل الخروج من الأجهزة الأخرى', 'The other devices are signed out'));
      await _loadSecurity();
    } catch (e) {
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    }
    if (mounted) setState(() => _ending = false);
  }

  Future<void> _legal() async {
    final privacy = await showAppSheet<bool>(
      context,
      (ctx) => AppSheetContent(icon: Icons.policy_outlined, title: 'legal_group_title'.tr, children: [
        AppSettingsTile(icon: Icons.privacy_tip_outlined, color: ctx.colors.primary, label: 'privacy_policy'.tr, onTap: () => Navigator.pop(ctx, true)),
        AppSettingsTile(icon: Icons.gavel_rounded, color: ctx.colors.primary, label: 'terms_of_service'.tr, onTap: () => Navigator.pop(ctx, false)),
      ]),
    );
    if (privacy != null && mounted) await openLegalPage(context, privacy: privacy);
  }

  /// The account tab's other settings: inline cards, or (D-2326) ONE grid of category boxes with Sign out last.
  List<Widget> _tabSettings() {
    if (!moreTilesOn) return adminSettingsGroups(context, account: false, prefs: false);
    return [
      AppSettingsCategoryList(
        groups: [for (final g in adminSettingsGroups(context, account: false, prefs: false, exit: false)) if (g.id != null) g],
        onOpen: (g) => openSettingsCategory(context, g),
        exit: adminLogoutBox(context),
      ),
    ];
  }

  Future<void> _logout() async {
    final ok = await Helpers.confirmDialog(context);
    if (ok == true && mounted) await context.read<ProfileProvider>().logout(context);
  }

  Widget _pair(bool two, Widget a, Widget b) => two
      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: a),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: b),
        ])
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: AppSpace.md), b]);

  Widget _personalCard(bool two) {
    final isSuper = _isSuper;
    final c = context.colors;
    final dob = DateTime.tryParse(_dob.text);
    return SupCard(
      title: 'admin_section_personal'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _pair(
          two,
          _labelled(
            '${'name_label'.tr} *',
            TextFormField(
              controller: _name,
              style: appFieldTextStyle(context),
              decoration: appFieldDecoration(context),
              validator: (v) => (v == null || v.trim().length < 2) ? 'admin_name_is_required'.tr : null,
            ),
          ),
          _labelled(
            'dob_label'.tr,
            InkWell(
              key: const ValueKey('profile_dob'),
              onTap: _pickDob,
              borderRadius: AppRadius.controlAll,
              child: InputDecorator(
                isEmpty: dob == null,
                decoration: appFieldDecoration(context, hint: '—'),
                child: dob == null ? null : Text(AppTime.wall(dob, pattern: 'dd / MM / y'), style: appFieldTextStyle(context)),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        if (isSuper)
          AppEmailField(controller: _email, label: 'admin_email'.tr)
        else ...[
          _labelled(
            'admin_email'.tr,
            InputDecorator(
              key: const ValueKey('profile_email_locked'),
              decoration: appFieldDecoration(context).copyWith(
                enabled: false,
                filled: true,
                fillColor: c.background,
                prefixIcon: Center(widthFactor: 1, heightFactor: 1, child: KitLineIcon('lock', size: AppIconSize.sm, color: c.textLight)),
              ),
              child: Text(_email.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: appFieldTextStyle(context).copyWith(color: c.textMedium)),
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Text('admin_email_super_only_hint'.tr, style: AppType.meta(context)),
        ],
      ]),
    );
  }

  Widget _contactCard() => SupCard(
        title: 'admin_section_contact'.tr,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppPhoneField(controller: _phone, label: 'admin_phone'.tr),
          const SizedBox(height: AppSpace.md),
          _labelled(
            'admin_country_code'.tr,
            TextFormField(controller: _country, textDirection: TextDirection.ltr, style: appFieldTextStyle(context), decoration: appFieldDecoration(context)),
          ),
        ]),
      );

  Widget _passwordCard(bool two, bool dirty) {
    final changed = parseUtc(_original['password_changed_at']);
    return SupCard(
      title: 'a2_acc_password'.tr,
      trailing: changed == null ? null : Text('${t('آخر تغيير', 'Last changed')} ${mdAgo(changed)}', style: AppType.meta(context)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _pair(
          two,
          AppPasswordField(controller: _password, label: t('كلمة مرور جديدة', 'New password'), required: false),
          AppPasswordField(controller: _confirm, label: t('أعد كتابتها', 'Type it again'), mustMatch: _password, required: false),
        ),
        const SizedBox(height: AppSpace.md),
        Wrap(
          spacing: AppSpace.md,
          runSpacing: AppSpace.xs,
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(dirty ? 'a2_acc_unsaved'.tr : 'a2_acc_no_changes'.tr, style: AppType.meta(context)),
            AppButton.primary(
              key: const ValueKey('profile_save'),
              label: 'save_changes'.tr,
              busy: _saving,
              onPressed: dirty ? _save : null,
            ),
          ],
        ),
      ]),
    );
  }

  Widget _mfaCard() {
    final s = _mfa;
    final on = s != null && s.enabled;
    final String text;
    if (s == null) {
      text = 'a2_acc_mfa_unknown'.tr;
    } else if (on) {
      final at = s.confirmedAt;
      text = (at == null ? 'a2_acc_mfa_on_d2'.tr : 'a2_acc_mfa_on_d'.tr.replaceAll('{date}', AppTime.date(at)))
          .replaceAll('{n}', appNumber(s.recoveryCodesLeft));
    } else {
      text = 'a2_acc_mfa_off_d'.tr;
    }
    return SupCard(
      title: 'a2_acc_mfa'.tr,
      trailing: s == null
          ? null
          : AppStatusBadge(
              label: on ? 'a2_acc_on'.tr : 'a2_acc_off'.tr,
              tone: on ? AppTone.success : AppTone.warning,
              dense: true,
            ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(text, style: AppType.meta(context)),
        const SizedBox(height: AppSpace.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppButton.primary(
              key: const ValueKey('profile_mfa'),
              label: on || s == null ? t('رموز الاسترداد', 'Recovery codes') : 'a2_acc_mfa_turn_on'.tr,
              size: AppButtonSize.sm,
              onPressed: _openMfa,
            ),
            // the two-step page turns it off (it asks for a code)
            if (on) AppButton.danger(label: t('إيقاف', 'Turn off'), size: AppButtonSize.sm, dangerOutline: true, onPressed: _openMfa),
          ]),
        ),
      ]),
    );
  }

  Widget _devicesCard() {
    final c = context.colors;
    final rows = _sessions;
    Widget content;
    if (rows == null) {
      content = _sessionsFailed
          ? Text('a2_acc_devices_failed'.tr, style: AppType.meta(context))
          : const SizedBox(height: AppTouch.min * 2, child: AppListSkeleton(items: 2));
    } else if (rows.isEmpty) {
      content = Text('a2_acc_devices_none'.tr, style: AppType.meta(context));
    } else {
      final shown = rows.take(5).toList();
      content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < shown.length; i++) ...[
          if (i > 0) Divider(height: AppSpace.lg, color: c.divider),
          _DeviceRow(
            row: shown[i],
            here: _isHere(shown[i]),
            onEnd: _canEndOne && !_isHere(shown[i]) && shown[i]['id'] != null ? () => _endOne(shown[i]) : null,
          ),
        ],
      ]);
    }
    return SupCard(
      title: 'a2_acc_devices'.tr,
      trailing: rows == null || rows.length < 2 || !_canEndOthers
          ? null
          : _TextAction(
              key: const ValueKey('profile_others'),
              label: t('خروج من البقية', 'Sign out of the rest'),
              onTap: _ending ? null : _endOthers,
            ),
      child: content,
    );
  }

  Widget _prefsCard() {
    final p = context.watch<ProfileProvider>();
    return SupCard(
      title: 'a2_acc_prefs'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('a2_acc_language'.tr, style: AppType.label(context))),
          AppLanguageSegmented(current: AppConfig.lang, onChanged: (l) => switchAppLanguage(context, l)),
        ]),
        Divider(height: AppSpace.lg, color: context.colors.divider),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('dark_mode'.tr, style: AppType.label(context)),
              Text('a2_acc_dark_d'.tr, style: AppType.meta(context)),
            ]),
          ),
          AppSwitch(value: p.darkMode, onChanged: (b) => p.changeMode(b), semanticLabel: 'dark_mode'.tr),
        ]),
      ]),
    );
  }
}

/// The super admin's role on the hero: the role's own gold (the reference's `.su-role`).
class _SuperPill extends StatelessWidget {
  const _SuperPill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit.role(AppRoleAccent.superAdmin);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [k.btnA, k.btnB]),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(label, maxLines: 1, style: AppType.meta(context).copyWith(color: k.btnFg, fontWeight: FontWeight.w600)),
    );
  }
}

/// A glass tag after a hero's title (the reference's `.k-tag` on the hero).
class AdminHeroTag extends StatelessWidget {
  const AdminHeroTag(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(label, maxLines: 1, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
    );
  }
}

/// A word that acts at the end of a title or a row.
class _TextAction extends StatelessWidget {
  const _TextAction({super.key, required this.label, required this.onTap, this.plain = false});

  final String label;
  final VoidCallback? onTap;

  /// Body ink instead of the area's.
  final bool plain;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: InkWell(
          borderRadius: AppRadius.chipAll,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
            child: Center(
              widthFactor: 1,
              child: Text(label,
                  style: AppType.label(context).copyWith(color: plain ? context.colors.textDark : AppAreaScope.of(context).ink, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      );
}

/// The hero's avatar: the photo (or the picked one, not saved yet) or the initial, in a glass ring; tap to change.
class AdminHeroAvatar extends StatelessWidget {
  const AdminHeroAvatar({super.key, this.gold = false, required this.name, this.bytes, required this.url, this.onTap});

  /// The super admin's gold disc (the reference).
  final bool gold;
  final String name;
  final Uint8List? bytes;
  final String url;

  /// Null: a plain avatar (the More page).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit.role(AppRoleAccent.superAdmin);
    final set = AppAreaScope.of(context);
    final initial = name.isEmpty ? '' : name.withoutTitle.characters.first.toUpperCase();
    final b = bytes;
    final ImageProvider? image = b != null
        ? MemoryImage(b)
        : url.isEmpty
            ? null
            : NetworkImage(url);
    return Semantics(
      button: onTap != null,
      label: onTap == null ? null : 'a2_acc_change_photo'.tr,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpace.xxs),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: gold ? [k.btnA, k.btnB] : [set.b, set.a]),
            border: Border.all(color: gold ? k.btnB.withValues(alpha: .6) : c.heroGlassBorder, width: AppSpace.xxs),
          ),
          child: CircleAvatar(
            radius: gold ? AppTouch.min - AppSpace.xs : AppTouch.min,
            backgroundColor: Colors.transparent,
            backgroundImage: image,
            child: image == null
                ? FittedBox(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.sm),
                      child: Text(initial, style: AppType.headline(context).copyWith(color: gold ? k.btnFg : c.onHero)),
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

/// One signed-in device: what it is (from the browser's or the app's user agent), where from and when, and
/// "This device" for the one in hand.
class _DeviceRow extends StatelessWidget {
  const _DeviceRow({required this.row, required this.here, this.onEnd});

  /// Signs this device out (a server that can end one session).
  final VoidCallback? onEnd;

  final Map<String, dynamic> row;
  final bool here;

  /// (name, is a phone) from a user agent.
  static (String, bool) describe(String ua) {
    final u = ua.toLowerCase();
    final os = u.contains('iphone')
        ? 'iPhone'
        : u.contains('ipad')
            ? 'iPad'
            : u.contains('android')
                ? 'Android'
                : u.contains('windows')
                    ? 'Windows'
                    : u.contains('mac os') || u.contains('macintosh')
                        ? 'Mac'
                        : u.contains('linux')
                            ? 'Linux'
                            : '';
    final browser = u.contains('edg/')
        ? 'Edge'
        : u.contains('chrome/')
            ? 'Chrome'
            : u.contains('firefox/')
                ? 'Firefox'
                : u.contains('safari/')
                    ? 'Safari'
                    : u.startsWith('dart/') || u.contains('okhttp') || u.contains('nextbrain')
                        ? 'a2_acc_app'.tr
                        : '';
    final phone = os == 'iPhone' || os == 'Android';
    final name = [os, browser].where((s) => s.isNotEmpty).join(AppConfig.lang == 'ar' ? '، ' : ', ');
    return (name.isEmpty ? 'a2_acc_unknown_device'.tr : name, phone);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (name, phone) = describe(asStr(row['user_agent']));
    final at = DateTime.tryParse(asStr(row['last_used_at'])) ?? DateTime.tryParse(asStr(row['created_at']));
    final place = asStr(row['city']);
    // the place and how long ago; the address only while the server names no place
    final sub = [
      if (place.isNotEmpty) place else if (asStr(row['ip']).isNotEmpty) asStr(row['ip']),
      if (here) t('نشط الآن', 'active now') else if (at != null) mdAgo(at.isUtc ? at : DateTime.parse('${at.toIso8601String()}Z')),
    ].join(t('، ', ', '));
    return Row(children: [
      Container(
        width: AppTouch.min,
        height: AppTouch.min,
        decoration: BoxDecoration(color: c.primaryTint, borderRadius: BorderRadius.circular(AppRadius.control)),
        child: Icon(phone ? Icons.smartphone_rounded : Icons.laptop_rounded, size: AppIconSize.md, color: c.primary),
      ),
      const SizedBox(width: AppSpace.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context)),
          if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ]),
      ),
      if (here) ...[
        const SizedBox(width: AppSpace.xs),
        AppStatusBadge(label: 'a2_acc_this_device'.tr, tone: AppTone.success, dense: true),
      ] else if (onEnd != null)
        _TextAction(label: t('خروج', 'Sign out'), onTap: onEnd, plain: true),
    ]);
  }
}
