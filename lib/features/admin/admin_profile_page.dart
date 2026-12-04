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
import 'package:flutter_education_app/design/app_badges.dart';
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/design/app_image_cropper.dart';
import 'package:flutter_education_app/design/app_inputs.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppHeroStat, AppListSkeleton, AppWidth, appConfirm;
import 'package:flutter_education_app/design/app_language_switch.dart' show AppLanguageSegmented, switchAppLanguage;
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/design/app_side_sheet.dart';
import 'package:flutter_education_app/design/app_states.dart' show AppErrorState, appErrorMessage;
import 'package:flutter_education_app/design/app_switch.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/auth/mfa.dart' show MfaStatus, RemoteMfaApi;
import 'package:flutter_education_app/features/courses/student/security/device_id_service.dart';
import 'package:flutter_education_app/features/profile/profile_provider.dart';
import 'package:flutter_education_app/utils/widget/editable_image.dart' show ImageSheetChoice, ImageSourceSheet;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'adm_kit.dart' show admRole;
import 'admin_common.dart';
import 'admin_mfa_page.dart' show AdminMfaPage;
import 'admin_more_page.dart' show adminSettingsGroups;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_e.dart' show SupStatusPill;

class _ProfileApi {
  static const me = '/api/v1/admin/me';
  static const sessions = '/api/v1/auth/me/sessions';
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
  String _thisDevice = '';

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

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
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
      var id = '';
      try {
        id = await DeviceIdService.instance.id();
      } catch (_) {/* no "This device" mark then */}
      final items = raw is Map ? raw['items'] : raw;
      if (!mounted) return;
      setState(() {
        _thisDevice = id;
        _sessions = [for (final r in (items is List ? items : const [])) if (r is Map) asMap(r)];
        _sessionsFailed = false;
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
  Future<void> _save() async {
    if (_saving) return;
    if (!_form.currentState!.validate()) return;

    final p = context.read<ProfileProvider>();
    final auth = context.read<MyAuthProvider>();
    final body = _changedFields();
    final hasImage = p.imageByte != null;

    if (body.isEmpty && !hasImage) {
      toast('admin_nothing_to_update'.tr);
      return;
    }

    setState(() => _saving = true);
    try {
      // 1. Picture first (same call the normal user's edit screen makes).
      if (p.imageFile != null) {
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
        _password.clear();
        _confirm.clear();
        await _load();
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
    context.watch<LangProvider>();
    final p = context.watch<ProfileProvider>();
    final dirty = _dirty;
    final ready = !_loading && !_failed;
    final name = _name.text.trim().isEmpty ? p.name.trim() : _name.text.trim();
    final superRole = _original.isEmpty ? _isSuper : asStr(_original['role']) == 'super-admin';
    final last = DateTime.tryParse(asStr(_original['last_login']));
    final since = DateTime.tryParse(asStr(_original['created_at']));
    final mfa = _mfa;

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
          if (widget.asTab) ...adminSettingsGroups(context, account: false, prefs: false),
        ];
        List<Widget> spaced(List<Widget> xs) => [
              for (var i = 0; i < xs.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.md), xs[i]],
            ];
        return SingleChildScrollView(
          primary: true,
          padding: SupPage.bodyPadding(context),
          child: Form(
            key: _form,
            child: two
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
      if (last != null) 'a2_acc_last_login'.tr.replaceAll('{t}', AppTime.dateTime(last)),
    ].join(' · ');

    return SupPage(
      role: admRole(context),
      title: 'admin_my_account'.tr,
      showBack: !widget.asTab,
      kicker: 'a2_account_kicker'.tr,
      headline: name.isEmpty ? 'a2_account_head'.tr : name,
      line: line.isEmpty ? null : line,
      dirty: dirty,
      onRefresh: () async {
        await _load();
        await _loadSecurity();
      },
      leading: _HeroAvatar(name: name, bytes: p.imageByte, url: p.imageUrl, onTap: _changePhoto),
      chips: [
        if (ready)
          AppStatusBadge(
            label: superRole ? 'admin_role_super_admin'.tr : 'admin_role_admin'.tr,
            tone: superRole ? AppTone.gold : AppTone.neutral,
          ),
        if (mfa != null && mfa.enabled) SupStatusPill(label: 'a2_acc_mfa_on'.tr),
        if (mfa != null && !mfa.enabled && mfa.allowed) SupStatusPill(label: 'a2_acc_mfa_off'.tr, ok: false),
      ],
      actions: [
        SupHeroButton(
          key: const ValueKey('profile_photo'),
          label: 'a2_acc_change_photo'.tr,
          icon: Icons.file_upload_outlined,
          onTap: _changePhoto,
        ),
      ],
      stats: !superRole || !ready
          ? const []
          : [
              AppHeroStat(value: _sessions == null ? '—' : '${_sessions!.length}', label: 'a2_acc_st_devices'.tr),
              AppHeroStat(
                  value: mfa == null || !mfa.enabled ? '—' : '${mfa.recoveryCodesLeft}', label: 'a2_acc_st_codes'.tr),
              AppHeroStat(value: since == null ? '—' : '${since.year}', label: 'a2_acc_st_since'.tr),
              AppHeroStat(value: '${asInt(_original['login_times'])}', label: 'a2_acc_st_logins'.tr),
            ],
      body: body,
    );
  }

  Widget _pair(bool two, Widget a, Widget b) => two
      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: a),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: b),
        ])
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, b]);

  Widget _personalCard(bool two) {
    final isSuper = _isSuper;
    final c = context.colors;
    return SupCard(
      title: 'admin_section_personal'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _pair(
          two,
          Field(
            controller: _name,
            label: '${'name_label'.tr} *',
            validator: (v) => (v == null || v.trim().length < 2) ? 'admin_name_is_required'.tr : null,
          ),
          GestureDetector(
            onTap: _pickDob,
            child: AbsorbPointer(child: Field(controller: _dob, label: 'dob_label'.tr, ltr: true)),
          ),
        ),
        AppEmailField(controller: _email, label: 'admin_email'.tr, enabled: isSuper),
        if (!isSuper)
          Row(children: [
            Icon(Icons.lock_outline_rounded, size: AppIconSize.xs, color: c.textLight),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text('admin_email_super_only_hint'.tr, style: AppType.meta(context))),
          ]),
      ]),
    );
  }

  Widget _contactCard() => SupCard(
        title: 'admin_section_contact'.tr,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppPhoneField(controller: _phone, label: 'admin_phone'.tr),
          Field(controller: _country, label: 'admin_country_code'.tr, ltr: true),
        ]),
      );

  Widget _passwordCard(bool two, bool dirty) => SupCard(
        title: 'a2_acc_password'.tr,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _pair(
            two,
            AppPasswordField(controller: _password, label: 'admin_new_password_optional'.tr, required: false),
            AppPasswordField(controller: _confirm, label: 'confirm_new_password'.tr, mustMatch: _password),
          ),
          const SizedBox(height: AppSpace.xs),
          Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppButton.primary(
                key: const ValueKey('profile_save'),
                label: 'save_changes'.tr,
                icon: Icons.check_rounded,
                busy: _saving,
                onPressed: dirty ? _save : null,
              ),
              Text(dirty ? 'a2_acc_unsaved'.tr : 'a2_acc_no_changes'.tr, style: AppType.meta(context)),
            ],
          ),
        ]),
      );

  Widget _mfaCard() {
    final s = _mfa;
    final on = s != null && s.enabled;
    final String text;
    if (s == null) {
      text = 'a2_acc_mfa_unknown'.tr;
    } else if (on) {
      final at = s.confirmedAt;
      text = (at == null ? 'a2_acc_mfa_on_d2'.tr : 'a2_acc_mfa_on_d'.tr.replaceAll('{date}', AppTime.date(at)))
          .replaceAll('{n}', '${s.recoveryCodesLeft}');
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
          child: on || s == null
              ? AppButton.secondary(
                  key: const ValueKey('profile_mfa'),
                  label: 'a2_acc_mfa_manage'.tr,
                  icon: Icons.key_rounded,
                  onPressed: _openMfa,
                )
              : AppButton.primary(
                  key: const ValueKey('profile_mfa'),
                  label: 'a2_acc_mfa_turn_on'.tr,
                  icon: Icons.shield_rounded,
                  onPressed: _openMfa,
                ),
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
          _DeviceRow(row: shown[i], here: _thisDevice.isNotEmpty && asStr(shown[i]['device_id']) == _thisDevice),
        ],
      ]);
    }
    return SupCard(
      title: 'a2_acc_devices'.tr,
      trailing: rows == null || rows.length <= 5
          ? null
          : Text(
              countText(rows.length, ar1: 'جهاز', ar2: 'جهازين', arFew: 'أجهزة', arMany: 'جهاز', en1: 'device', en: 'devices'),
              style: AppType.meta(context)),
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

/// The hero's avatar: the photo (or the picked one, not saved yet) or the initial, in a glass ring; tap to change.
class _HeroAvatar extends StatelessWidget {
  const _HeroAvatar({required this.name, required this.bytes, required this.url, required this.onTap});

  final String name;
  final Uint8List? bytes;
  final String url;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initial = name.isEmpty ? '' : name.characters.first.toUpperCase();
    final b = bytes;
    final ImageProvider? image = b != null
        ? MemoryImage(b)
        : url.isEmpty
            ? null
            : NetworkImage(url);
    return Semantics(
      button: true,
      label: 'a2_acc_change_photo'.tr,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpace.xxs),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.heroGlassBorder, width: AppSpace.xxs),
          ),
          child: CircleAvatar(
            radius: AppTouch.min,
            backgroundColor: c.primaryFill,
            backgroundImage: image,
            child: image == null
                ? FittedBox(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.sm),
                      child: Text(initial, style: AppType.headline(context).copyWith(color: c.onHero)),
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
  const _DeviceRow({required this.row, required this.here});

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
    final sub = [
      if (asStr(row['ip']).isNotEmpty) asStr(row['ip']),
      if (at != null) AppTime.dateTime(at),
    ].join(' · ');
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
      ],
    ]);
  }
}
