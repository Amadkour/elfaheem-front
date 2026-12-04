// features/admin/admin_auth_settings_page.dart
// Admin: how accounts are verified, what the login form accepts, how codes are sent (the reference's SupPlatform
// screen=auth): channels with their status and a check sheet, the login identifiers, the sticky save bar.
// Open it from the admin services (Support & security):
//   Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminAuthSettingsPage()));
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:provider/provider.dart';

import '../auth/verify_way.dart';
import 'admin_common.dart' show t;
import 'sup/sup_kit.dart';
import 'sup/sup_parts_d.dart';

class AdminAuthSettingsPage extends StatefulWidget {
  const AdminAuthSettingsPage({super.key});

  @override
  State<AdminAuthSettingsPage> createState() => _AdminAuthSettingsPageState();
}

class _AdminAuthSettingsPageState extends State<AdminAuthSettingsPage> {
  final _api = ApiClient();
  bool _loading = true, _saving = false;

  /// Set when the load failed: the page shows the error and Retry and NO form (a form with defaults and a live
  /// Save would overwrite the real sign-in settings).
  Object? _error;
  DateTime? _loadedAt;

  /// Offering order when several ways are allowed: Telegram > E-mail > WhatsApp > SMS.
  static const _order = [VerifyWay.telegram, VerifyWay.email, VerifyWay.whatsapp, VerifyWay.sms];

  final Set<String> _ways = {'email'};
  final Set<String> _login = {'email'};
  bool _requireAll = false;
  String _default = 'auto'; // auto | a selected way
  String _waDelivery = 'auto'; // auto | link | code
  Map _avail = const {};

  /// "Sign in with username" (`username_login`); null = the server has no such setting yet (tile hidden, not sent).
  bool? _usernameLogin;

  /// What the server held at the last load / save: the unsaved-changes guard and the "login identifiers changed" check.
  String _saved = '';
  Set<String> _savedLogin = {};
  bool? _savedUsername;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _snapshot() => [
        (_ways.toList()..sort()).join(','),
        (_login.toList()..sort()).join(','),
        _requireAll,
        _default,
        _waDelivery,
        _usernameLogin,
      ].join('|');

  bool get _dirty => !_loading && _error == null && _snapshot() != _saved;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.get('/api/v1/admin/settings');
      if (r is! Map) throw StateError('settings');
      _raw = Map.of(r);
      _apply(r);
      _loadedAt = DateTime.now();
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  /// The settings as the server sent them (Undo puts them back).
  Map? _raw;

  void _apply(Map r) {
    final w = r['verification_methods'];
    if (w is List && w.isNotEmpty) {
      _ways
        ..clear()
        ..addAll(w.map((e) => e.toString()));
    }
    final l = r['login_identifiers'];
    if (l is List && l.isNotEmpty) {
      _login
        ..clear()
        ..addAll(l.map((e) => e.toString()));
    }
    _requireAll = r['verification_require_all'] == true;
    _default = (r['default_verification_way'] ?? 'auto').toString();
    _waDelivery = (r['whatsapp_delivery'] ?? 'auto').toString();
    if (r.containsKey('username_login')) _usernameLogin = r['username_login'] != false;
    _avail = r['availability'] is Map ? r['availability'] as Map : const {};
    _markSaved();
  }

  void _markSaved() {
    _saved = _snapshot();
    _savedLogin = {..._login};
    _savedUsername = _usernameLogin;
  }

  Future<void> _save() async {
    if (_saving || _error != null) return;
    final loginChanged = !(_savedLogin.length == _login.length && _savedLogin.containsAll(_login)) ||
        _savedUsername != _usernameLogin;
    if (loginChanged) {
      final ok = await showSupConfirm(
        context,
        title: 'a2d_auth_login_q'.tr,
        message: t(
          'سيتغيّر ما يقبله نموذج تسجيل الدخول (البريد / الهاتف / اسم المستخدم). من يستخدم طريقة تم إيقافها لن يتمكن من الدخول بها.',
          'The sign-in form will accept different identifiers (e-mail / phone / username). People who sign in with a method you switched off will no longer be able to use it.',
        ),
        icon: DirIcons.login,
        danger: true,
        confirmLabel: 'save'.tr,
        consequences: [
          SupConsequence('a2d_auth_login_c1'.tr, warn: true),
          SupConsequence('a2d_auth_login_c2'.tr),
        ],
      );
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    try {
      final body = {
        'verification_methods': _order.where((w) => _ways.contains(w.name)).map((w) => w.name).toList(),
        'verification_require_all': _requireAll && _hasEmail && _hasPhone,
        'default_verification_way': _ways.contains(_default) ? _default : 'auto',
        'whatsapp_delivery': _waDelivery,
        'login_identifiers': ['email', 'phone'].where(_login.contains).toList(),
        'username_login': ?_usernameLogin,
      };
      final r = await _api.put('/api/v1/admin/settings', body: body);
      if (r is Map && r['availability'] is Map) _avail = r['availability'] as Map;
      _raw = {...?_raw, ...body, 'availability': _avail};
      _markSaved();
      showAppNotice('auth_saved'.tr);
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
    }
    if (mounted) setState(() => _saving = false);
  }

  bool get _hasEmail => _ways.contains('email');
  bool get _hasPhone => _ways.any((w) => w != 'email');

  bool _ok(String key) => (_avail[key] is Map ? _avail[key]['ok'] : true) != false;

  List _missing(String key) =>
      (_avail[key] is Map && _avail[key]['missing'] is List) ? _avail[key]['missing'] as List : const [];

  /// What the server does for a way: "code" or "link" (WhatsApp follows the setting).
  String _delivery(VerifyWay w) {
    switch (w) {
      case VerifyWay.telegram:
        return 'link';
      case VerifyWay.whatsapp:
        if (_waDelivery != 'auto') return _waDelivery;
        if (_ok('whatsapp_link')) return 'link';
        return _ok('whatsapp_code') ? 'code' : 'link';
      default:
        return 'code';
    }
  }

  String _availKey(VerifyWay w) => switch (w) {
        VerifyWay.email => 'email',
        VerifyWay.telegram => 'telegram',
        VerifyWay.sms => 'sms',
        VerifyWay.whatsapp => _delivery(w) == 'link' ? 'whatsapp_link' : 'whatsapp_code',
      };

  String _name(VerifyWay w) => 'verify_way_${w.name}'.tr;

  void _toggleWay(VerifyWay w, bool on) {
    if (!on && _ways.length <= 1) {
      showAppNotice('auth_keep_one'.tr, error: true);
      return;
    }
    setState(() {
      if (on) {
        _ways.add(w.name);
      } else {
        _ways.remove(w.name);
        if (_default == w.name) _default = 'auto';
      }
    });
  }

  void _toggleLogin(String key, bool on) {
    if (!on && _login.length <= 1) {
      showAppNotice('auth_keep_one'.tr, error: true);
      return;
    }
    setState(() => on ? _login.add(key) : _login.remove(key));
  }

  // ── pieces ───────────────────────────────────────────────────────────────

  /// How many of the six settings differ from the server's.
  int get _changes {
    if (_loading || _error != null) return 0;
    final a = _snapshot().split('|'), b = _saved.split('|');
    if (a.length != b.length) return 1;
    var n = 0;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) n++;
    }
    return n;
  }

  void _undo() {
    final r = _raw;
    if (r == null) return;
    setState(() => _apply(r));
  }

  /// The "check a channel" sheet: is it set up, how it delivers, and the message people get.
  void _openCheck(VerifyWay w) {
    final key = _availKey(w);
    showAppSheet<void>(
      context,
      (ctx) => AuthChannelCheckView(
        name: _name(w),
        icon: w.icon,
        ready: _ok(key),
        link: _delivery(w) == 'link',
        missing: [for (final m in _missing(key)) '$m'],
        onClose: () => Navigator.of(ctx).pop(),
      ),
      mode: AppSheetMode.side,
    );
  }

  Widget _wayRow(VerifyWay w, {required bool last}) {
    final c = context.colors;
    final on = _ways.contains(w.name);
    final good = _ok(_availKey(w));
    final d = _delivery(w);
    final missing = _missing(_availKey(w));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          SupGlyph(w.icon, good ? supRoleTone(context) : c.kit.warn),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_name(w), style: AppType.bodyStrong(context)),
              const SizedBox(height: AppSpace.xxs / 2),
              Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                SupStatusDot(
                  label: good ? 'a2d_auth_ready'.tr : 'a2d_auth_setup'.tr,
                  tone: good ? c.kit.ok : c.kit.warn,
                ),
                if (good) Text(d == 'link' ? 'auth_delivery_link'.tr : 'auth_delivery_code'.tr, style: AppType.meta(context)),
              ]),
            ]),
          ),
          AppSpace.gapXs,
          AppButton.ghost(
            key: ValueKey('auth.check.${w.name}'),
            label: 'a2d_auth_check'.tr,
            size: AppButtonSize.sm,
            onPressed: () => _openCheck(w),
          ),
          MergeSemantics(
            child: Semantics(
              label: _name(w),
              child: AppSwitch(key: ValueKey('auth.way.${w.name}'), value: on, onChanged: (v) => _toggleWay(w, v)),
            ),
          ),
        ]),
        if (!good) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(
            t('غير مفعّلة على الخادم بعد، ولن تظهر للمستخدمين حتى يتم إعدادها.',
                'Not set up on the server yet, so people will not be offered it until it is.'),
            style: AppType.meta(context).copyWith(color: c.warning),
          ),
          if (missing.isNotEmpty)
            Text(t('للمطوّر: ', 'For the developer: ') + missing.join(', '), style: AppType.overline(context)),
        ],
      ]),
    );
  }

  // ── build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    context.watch<LangProvider>(); // whole page re-translates when the language changes
    final selectedWays = _order.where((w) => _ways.contains(w.name)).toList();
    final failed = !_loading && _error != null;
    final ready = _loading || failed ? 0 : _order.where((w) => _ok(_availKey(w))).length;
    final setup = _loading || failed ? 0 : _order.length - ready;
    final logins = _login.length + (_usernameLogin == true ? 1 : 0);
    final known = !_loading && !failed;

    final verify = SupPanel(
      title: 'auth_verify_by'.tr,
      gap: 0,
      children: [
        Text('auth_verify_by_hint'.tr, style: AppType.meta(context)),
        for (var i = 0; i < _order.length; i++) _wayRow(_order[i], last: i == _order.length - 1),
        if (_hasEmail && _hasPhone)
          SupSwitchRow(
            key: const ValueKey('auth.require_all'),
            title: 'auth_require_all'.tr,
            subtitle: 'auth_require_all_hint'.tr,
            value: _requireAll,
            last: true,
            onChanged: (v) => setState(() => _requireAll = v),
          ),
      ],
    );
    final first = SupPanel(title: 'auth_offer_first'.tr, children: [
      Text('auth_offer_first_hint'.tr, style: AppType.meta(context)),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppChoiceChip(
          label: 'auth_automatic'.tr,
          icon: Icons.auto_awesome_rounded,
          selected: _default == 'auto',
          onTap: () => setState(() => _default = 'auto'),
        ),
        for (final w in selectedWays)
          AppChoiceChip(
            label: _name(w),
            icon: w.icon,
            selected: _default == w.name,
            onTap: () => setState(() => _default = w.name),
          ),
      ]),
      if (_ways.contains('whatsapp')) ...[
        Text('auth_wa_title'.tr, style: AppType.bodyStrong(context)),
        for (final (v, k) in const [('auto', 'auth_wa_auto'), ('link', 'auth_wa_link'), ('code', 'auth_wa_code')])
          SupOptionCard(
            key: ValueKey('auth.wa.$v'),
            title: k.tr,
            subtitle: '${k}_d'.tr,
            selected: _waDelivery == v,
            onTap: () => setState(() => _waDelivery = v),
          ),
      ],
    ]);
    final login = SupPanel(title: 'auth_login_with'.tr, gap: 0, children: [
      Text('auth_login_with_hint'.tr, style: AppType.meta(context)),
      SupSwitchRow(
        key: const ValueKey('auth.login.email'),
        leading: SupGlyph(Icons.alternate_email_rounded, supRoleTone(context)),
        title: 'auth_login_email'.tr,
        value: _login.contains('email'),
        onChanged: (v) => _toggleLogin('email', v),
      ),
      SupSwitchRow(
        key: const ValueKey('auth.login.phone'),
        leading: SupGlyph(Icons.phone_iphone_rounded, supRoleTone(context)),
        title: 'auth_login_phone'.tr,
        value: _login.contains('phone'),
        last: _usernameLogin == null,
        onChanged: (v) => _toggleLogin('phone', v),
      ),
      // independent of the two above: a username works next to e-mail and / or phone
      if (_usernameLogin != null)
        SupSwitchRow(
          key: const ValueKey('auth.login.username'),
          leading: SupGlyph(Icons.person_pin_rounded, supRoleTone(context)),
          title: 'auth_login_username'.tr,
          subtitle: 'auth_login_username_hint'.tr,
          value: _usernameLogin!,
          last: true,
          onChanged: (v) => setState(() => _usernameLogin = v),
        ),
      const SizedBox(height: AppSpace.xs),
      SupBanner(tone: SupBannerTone.warn, text: 'a2d_auth_login_note'.tr),
    ]);

    return SupPage(
      kicker: 'a2d_auth_kicker'.tr,
      headline: 'a2_auth_head'.tr,
      line: 'a2_auth_line'.tr,
      width: AppWidth.content,
      title: 'auth_settings_title'.tr,
      onRefresh: _loading || _saving ? null : _load,
      updatedAt: _loadedAt,
      dirty: _dirty,
      stats: [
        AppHeroStat(value: known ? '$ready' : '—', label: 'a2d_auth_stat_ready'.tr),
        AppHeroStat(value: known ? '${_ways.length}' : '—', label: 'a2d_auth_stat_ways'.tr),
        AppHeroStat(value: known ? '$logins' : '—', label: 'a2d_auth_stat_login'.tr),
        AppHeroStat(value: known ? '$setup' : '—', label: 'a2d_auth_stat_setup'.tr),
      ],
      body: _loading
          ? const AppListSkeleton()
          : failed
              // no form and no Save at all while the settings could not be loaded
              ? Center(child: AppErrorState(message: appErrorMessage(_error), onRetry: _load))
              : SupSaveDock(
                  bar: _dirty
                      ? SupSaveBar(count: _changes, busy: _saving, onUndo: _saving ? null : _undo, onSave: _save)
                      : null,
                  child: ListView(
                    padding: SupPage.bodyPadding(context, fab: true),
                    children: [
                      if (setup > 0) ...[
                        SupBanner(
                          tone: SupBannerTone.warn,
                          icon: Icons.warning_amber_rounded,
                          text: 'a2d_auth_setup_banner'.tr.replaceAll('{n}', '$setup'),
                        ),
                        AppSpace.gapMd,
                      ],
                      SupGrid(stretch: false, children: [
                        verify,
                        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [login, AppSpace.gapMd, first]),
                      ]),
                    ],
                  ),
                ),
    );
  }
}

/// The "check a channel" panel over plain values: whether the server can send through it, how (a code or a link),
/// what it still misses (for the developer), and the message people get. Sending a test message needs a server
/// route that does not exist yet, so the panel checks and previews only.
class AuthChannelCheckView extends StatelessWidget {
  const AuthChannelCheckView({
    super.key,
    required this.name,
    required this.icon,
    required this.ready,
    required this.link,
    required this.onClose,
    this.missing = const [],
  });

  final String name;
  final IconData icon;
  final bool ready;
  final bool link;
  final List<String> missing;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: AppSpace.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          SupGlyph(icon, ready ? supRoleTone(context) : c.kit.warn),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('a2d_auth_check_title'.tr.replaceAll('{x}', name), style: AppType.section(context)),
              const SizedBox(height: AppSpace.xxs / 2),
              SupStatusDot(label: ready ? 'a2d_auth_ready'.tr : 'a2d_auth_setup'.tr, tone: ready ? c.kit.ok : c.kit.warn),
            ]),
          ),
        ]),
        AppSpace.gapMd,
        Text('a2d_auth_preview'.tr, style: AppType.meta(context)),
        const SizedBox(height: AppSpace.xxs),
        Container(
          padding: AppSpace.card,
          decoration: BoxDecoration(
            color: c.kit.well,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Text(link ? 'a2d_auth_preview_link'.tr : 'a2d_auth_preview_code'.tr, style: AppType.body(context)),
        ),
        AppSpace.gapMd,
        SupBanner(
          tone: ready ? SupBannerTone.ok : SupBannerTone.warn,
          text: ready ? 'a2d_auth_check_ok'.tr : 'a2d_auth_check_bad'.tr,
        ),
        if (missing.isNotEmpty) ...[
          AppSpace.gapSm,
          Text(t('للمطوّر: ', 'For the developer: ') + missing.join(', '), style: AppType.overline(context)),
        ],
        AppSpace.gapMd,
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AppButton.secondary(key: const ValueKey('auth.check.close'), label: 'a2d_close'.tr, onPressed: onClose),
        ),
      ]),
    );
  }
}
