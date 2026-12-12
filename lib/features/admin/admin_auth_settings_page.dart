// features/admin/admin_auth_settings_page.dart
// Admin: how accounts are verified, what the login form accepts, how codes are sent (the reference's SupPlatform
// screen=auth): channels with their status and a check sheet, the login identifiers, the sticky save bar.
// Open it from the admin services (Support & security):
//   Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminAuthSettingsPage()));
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber, appPercent;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:provider/provider.dart';

import '../auth/auth_provider.dart' show MyAuthProvider;
import '../auth/verify_way.dart';
import 'admin_common.dart' show t;
import 'admin_labels.dart' show disposeAfterRoute;
import 'admin_message_log_page.dart' show AdminMessageLogPage;
import 'governance/audit_log_page.dart' show AdminAuditLogPage;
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
  static const _order = [VerifyWay.email, VerifyWay.sms, VerifyWay.whatsapp, VerifyWay.telegram];

  final Set<String> _ways = {'email'};
  final Set<String> _login = {'email'};
  bool _requireAll = false;
  String _default = 'auto'; // auto | a selected way
  String _waDelivery = 'auto'; // auto | link | code
  Map _avail = const {};

  /// "Sign in with username" (`username_login`); null = the server has no such setting yet (tile hidden, not sent).
  bool? _usernameLogin;

  /// Admin safety (`admin_security`), null while the server does not send it: the card is not drawn and not sent.
  bool? _adminMfa, _adminLogout;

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
        _adminMfa,
        _adminLogout,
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
    final sec = r['admin_security'];
    _adminMfa = sec is Map && sec['mfa_required'] is bool ? sec['mfa_required'] as bool : null;
    _adminLogout = sec is Map && sec['auto_logout'] is bool ? sec['auto_logout'] as bool : null;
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
        icon: Icons.key_rounded,
        confirmLabel: t('تأكيد التغيير', 'Confirm the change'),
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
        if (_adminMfa != null || _adminLogout != null)
          'admin_security': {'mfa_required': ?_adminMfa, 'auto_logout': ?_adminLogout},
      };
      final r = await _api.put('/api/v1/admin/settings', body: body);
      if (r is Map && r['availability'] is Map) _avail = r['availability'] as Map;
      // the answer is the whole settings object on a newer server; the parts we did not send (the sign-out hours) stay
      _raw = {
        ...?_raw,
        ...body,
        if (body['admin_security'] case final Map sent) 'admin_security': {...?(_raw?['admin_security'] as Map?), ...sent},
        if (r is Map) ...Map<String, dynamic>.from(r),
        'availability': _avail,
      };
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

  String _name(VerifyWay w) => switch (w) {
        VerifyWay.email => t('البريد الإلكتروني', 'Email'),
        VerifyWay.sms => t('رسائل الهاتف SMS', 'SMS'),
        _ => 'verify_way_${w.name}'.tr,
      };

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

  /// How many of the settings differ from the server's.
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

  /// What the server says about a channel beyond "connected" (the provider, the sender), when it says it.
  String? _detail(String key) {
    final a = _avail[key];
    if (a is! Map) return null;
    final s = t('${a['detail_ar'] ?? ''}', '${a['detail_en'] ?? ''}').trim();
    return s.isEmpty ? null : s;
  }

  /// The channel sheet: is it set up, how it delivers, the message people get and, on a server that can send one, a
  /// test message (`test_send` in the settings).
  void _openCheck(VerifyWay first) {
    final canSend = _raw?['test_send'] == true;
    final to = TextEditingController(text: first == VerifyWay.email ? (context.read<MyAuthProvider>().currentUser?.gmail ?? '') : '');
    var w = first;
    var busy = false;
    (String, bool)? last;
    showAppSheet<void>(
      context,
      (ctx) => StatefulBuilder(builder: (ctx, set) {
        final key = _availKey(w);
        return AuthChannelCheckView(
          name: _name(w),
          icon: w.icon,
          ready: _ok(key),
          link: _delivery(w) == 'link',
          missing: [for (final m in _missing(key)) '$m'],
          channels: {for (final x in _order) x.name: _name(x)},
          channel: w.name,
          onChannel: (v) => set(() {
            w = VerifyWay.values.byName(v);
            last = null;
            to.clear();
          }),
          to: canSend ? to : null,
          email: w == VerifyWay.email,
          hint: w == VerifyWay.telegram ? t('رقم المحادثة في تيليجرام، لمن بدأ المحادثة مع البوت', 'The numeric chat id of someone who started the bot') : null,
          busy: busy,
          last: last,
          onSend: !canSend
              ? null
              : () async {
                  set(() => busy = true);
                  try {
                    await _api.post('/api/v1/admin/settings/test-message', body: {'channel': w.name, 'to': to.text.trim()});
                    last = (t('وصلت الرسالة التجريبية', 'The test message was sent'), true);
                  } catch (e) {
                    last = (appErrorMessage(e), false);
                  }
                  if (ctx.mounted) set(() => busy = false);
                },
          onClose: () => Navigator.of(ctx).pop(),
        );
      }),
      mode: AppSheetMode.side,
    ).whenComplete(() => disposeAfterRoute([to]));
  }

  /// One channel (`.pl-chan`): its tile, name and state, what it uses, the check button (a wide page) and its switch;
  /// a channel the server cannot use yet wears the red edge.
  Widget _wayRow(VerifyWay w) {
    final c = context.colors;
    final on = _ways.contains(w.name);
    final key = _availKey(w);
    final good = _ok(key);
    final missing = _missing(key);
    final wide = MediaQuery.sizeOf(context).width >= AppWidth.reading.max;
    final line = !good
        ? t('غير مربوطة على الخادم بعد، ولن تظهر للمستخدمين حتى تُربط.', 'Not set up on the server yet, so people are not offered it.')
        : [?_detail(key), _delivery(w) == 'link' ? 'auth_delivery_link'.tr : 'auth_delivery_code'.tr].join('، ');
    final (st, tone) = !good
        ? (t('غير مربوط', 'Not connected'), c.kit.error)
        : on
            ? ('a2d_auth_ready'.tr, c.kit.ok)
            : (t('جاهز', 'Ready'), c.kit.warn);
    final check = good ? 'a2d_auth_check'.tr : t('ما الناقص؟', 'What is missing?');
    return Material(
      color: good ? c.cardBg : Color.alphaBlend(c.kit.error.tint.withValues(alpha: .45), c.cardBg),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        side: BorderSide(color: good ? c.divider : c.kit.error.color.withValues(alpha: .35), width: AppBorder.strong),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        onTap: () => _openCheck(w),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md - AppSpace.hair),
          child: Row(children: [
            SupGlyph(w.icon, KitTone(c.textDark, c.kit.well, c.textDark)),
            AppSpace.gapSm,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(_name(w), style: AppType.bodyStrong(context)),
                  SupStatusDot(label: st, tone: tone),
                ]),
                const SizedBox(height: AppSpace.hair),
                Text(line, style: AppType.meta(context)),
                if (!good && missing.isNotEmpty)
                  Text(t('للمطوّر: ', 'For the developer: ') + missing.join(', '), style: AppType.overline(context)),
              ]),
            ),
            if (wide) ...[
              AppSpace.gapXs,
              AppButton.secondary(
                key: ValueKey('auth.check.${w.name}'),
                label: _raw?['test_send'] == true && good ? t('رسالة تجريبية', 'Test message') : check,
                size: AppButtonSize.sm,
                onPressed: () => _openCheck(w),
              ),
            ],
            AppSpace.gapSm,
            AppSwitch(
                key: ValueKey('auth.way.${w.name}'), value: on, semanticLabel: _name(w), onChanged: (v) => _toggleWay(w, v)),
          ]),
        ),
      ),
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

    final verify = SupPanel(title: 'auth_verify_by'.tr, children: [
      for (final w in _order) _wayRow(w),
      SupGrid(stretch: false, gap: AppSpace.sm, runGap: 0, min: AppWidth.control, children: [
        AppPicker<String>(
          key: const ValueKey('auth.first'),
          label: 'auth_offer_first'.tr,
          value: _ways.contains(_default) ? _default : 'auto',
          options: {'auto': 'auth_automatic'.tr, for (final w in selectedWays) w.name: _name(w)},
          onChanged: (v) => setState(() => _default = v ?? 'auto'),
        ),
        if (_ways.contains('whatsapp'))
          AppPicker<String>(
            key: const ValueKey('auth.wa'),
            label: 'auth_wa_title'.tr,
            value: _waDelivery,
            options: {for (final v in const ['auto', 'link', 'code']) v: 'auth_wa_$v'.tr},
            onChanged: (v) => setState(() => _waDelivery = v ?? 'auto'),
          ),
      ]),
      if (_hasEmail && _hasPhone)
        SupSwitchRow(
          key: const ValueKey('auth.require_all'),
          title: 'auth_require_all'.tr,
          subtitle: t('يؤكد المستخدم الاثنين قبل أن يكمل', 'People confirm both before they go on'),
          value: _requireAll,
          last: true,
          onChanged: (v) => setState(() => _requireAll = v),
        ),
    ]);
    final loginDirty = !(_savedLogin.length == _login.length && _savedLogin.containsAll(_login)) || _savedUsername != _usernameLogin;
    final login = SupPanel(title: 'auth_login_with'.tr, gap: AppSpace.xs, children: [
      Wrap(spacing: AppSpace.xs, children: [
        AppChoiceChip(
          key: const ValueKey('auth.login.email'),
          label: 'auth_login_email'.tr,
          selected: _login.contains('email'),
          onTap: () => _toggleLogin('email', !_login.contains('email')),
        ),
        AppChoiceChip(
          key: const ValueKey('auth.login.phone'),
          label: 'auth_login_phone'.tr,
          selected: _login.contains('phone'),
          onTap: () => _toggleLogin('phone', !_login.contains('phone')),
        ),
        // independent of the two above: a username works next to e-mail and / or phone
        if (_usernameLogin != null)
          AppChoiceChip(
            key: const ValueKey('auth.login.username'),
            label: t('اسم المستخدم', 'Username'),
            selected: _usernameLogin!,
            onTap: () => setState(() => _usernameLogin = !_usernameLogin!),
          ),
      ]),
      Text(
        t('يجب إبقاء طريقة واحدة على الأقل. تغييرها يطلب تأكيدًا لأنه يؤثر في كل المستخدمين.',
            'Keep at least one way. Changing them asks for a confirmation, because it affects everyone.'),
        style: AppType.meta(context),
      ),
      AppSpace.gapXs,
      AppButton.secondary(
        key: const ValueKey('auth.login.save'),
        label: t('حفظ طرق الدخول', 'Save the sign-in ways'),
        expand: true,
        onPressed: loginDirty && !_saving ? _save : null,
      ),
    ]);
    final notices = [for (final n in (_raw?['notifications'] as List? ?? const [])) if (n is Map) n];
    final side = <Widget>[
      login,
      // what carries the notifications, when the server tells it
      if (notices.isNotEmpty)
        SupPanel(title: t('الإشعارات', 'Notifications'), gap: 0, children: [
          for (var i = 0; i < notices.length; i++) ...[
            if (i > 0) const SupDashedLine(),
            _noticeRow(notices[i]),
          ],
        ]),
      if (_adminMfa != null || _adminLogout != null)
        SupPanel(title: t('أمان المشرفين', 'Admin safety'), gap: 0, children: [
          if (_adminMfa != null)
            SupSwitchRow(
              key: const ValueKey('auth.admin.mfa'),
              title: t('التحقق بخطوتين إلزامي للمشرفين', 'Two-step sign-in required for admins'),
              subtitle: t('لا يمكن إيقافه للمشرف العام', 'It cannot be switched off for the super admin'),
              value: _adminMfa!,
              last: _adminLogout == null,
              onChanged: (v) => setState(() => _adminMfa = v),
            ),
          if (_adminLogout != null)
            SupSwitchRow(
              key: const ValueKey('auth.admin.logout'),
              title: t('تسجيل خروج تلقائي بعد ${appNumber(_logoutHours)} ساعة', 'Sign out after ${appNumber(_logoutHours)} hours'),
              subtitle: t('لوحة التحكم فقط', 'The admin panel only'),
              value: _adminLogout!,
              last: true,
              onChanged: (v) => setState(() => _adminLogout = v),
            ),
        ]),
    ];
    final unset = [for (final w in _order) if (known && !_ok(_availKey(w))) _name(w)];
    final stats = _raw?['otp_stats'];
    final otp = stats is Map && stats['success_pct'] is num ? stats['success_pct'] as num : null;
    final wide = MediaQuery.sizeOf(context).width >= AppWidth.reading.max;

    return SupPage(
      kicker: 'a2d_auth_kicker'.tr,
      headline: 'a2_auth_head'.tr,
      line: 'a2_auth_line'.tr,
      width: AppWidth.content,
      title: 'auth_settings_title'.tr,
      onRefresh: _loading || _saving ? null : _load,
      updatedAt: _loadedAt,
      dirty: _dirty,
      actions: [
        if (_raw?['message_log'] == true) ...[
          SupHeroButton(
            key: const ValueKey('auth.message_log'),
            label: t('سجل الرسائل', 'Message log'),
            icon: Icons.forward_to_inbox_rounded,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminMessageLogPage())),
          ),
          SupMoreButton(items: [SupMenuItem(label: 'a2d_change_log'.tr, icon: Icons.history_rounded, onTap: _openChangeLog)]),
        ] else
          SupHeroButton(label: 'a2d_change_log'.tr, icon: Icons.history_rounded, onTap: _openChangeLog),
      ],
      stats: [
        AppHeroStat(
            value: known
                ? t('${appNumber(ready)} من ${appNumber(_order.length)}', '${appNumber(ready)} of ${appNumber(_order.length)}')
                : '—',
            label: 'a2d_auth_stat_ready'.tr),
        // how many codes worked, when the server counts them; else how many ways are on
        otp == null
            ? AppHeroStat(value: known ? appNumber(_ways.length) : '—', label: 'a2d_auth_stat_ways'.tr)
            : AppHeroStat(
                value: appPercent(otp, decimals: 1), label: t('نجاح رموز التحقق، ٧ أيام', 'codes that worked, 7 days')),
        AppHeroStat(value: known ? appNumber(logins) : '—', label: 'a2d_auth_stat_login'.tr),
        AppHeroStat(
            value: known ? appNumber(setup) : '—',
            label: 'a2d_auth_stat_setup'.tr,
            delta: unset.isEmpty ? null : unset.join('، ')),
      ],
      overlap: unset.isEmpty
          ? null
          : SupBanner(
              tone: SupBannerTone.warn,
              icon: Icons.sms_outlined,
              lead: t('قنوات غير مربوطة: ${unset.join('، ')}.', 'Not connected: ${unset.join(', ')}.'),
              text: t('لن تُعرض على المستخدمين حتى تُربط، وتصلهم الرموز على القنوات الأخرى.',
                  'People are not offered them until they are set up; codes reach them through the other channels.'),
            ),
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
                      if (wide)
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(flex: 10, child: verify),
                          AppSpace.gapMd,
                          Expanded(flex: 7, child: _stack(side)),
                        ])
                      else
                        _stack([verify, ...side]),
                    ],
                  ),
                ),
    );
  }

  void _openChangeLog() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminAuditLogPage()));

  int get _logoutHours {
    final sec = _raw?['admin_security'];
    return sec is Map && sec['auto_logout_hours'] is num ? (sec['auto_logout_hours'] as num).toInt() : 12;
  }

  static Widget _stack(List<Widget> cards) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < cards.length; i++) ...[if (i > 0) AppSpace.gapMd, cards[i]],
      ]);

  /// One carrier of the notifications (`notifications[]`: {key, ok, title_ar, title_en, detail_ar, detail_en}).
  Widget _noticeRow(Map n) {
    final c = context.colors;
    final ok = n['ok'] == true;
    final detail = t('${n['detail_ar'] ?? ''}', '${n['detail_en'] ?? ''}');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('${n['title_ar'] ?? ''}', '${n['title_en'] ?? ''}'), style: AppType.bodyStrong(context)),
            if (detail.isNotEmpty) Text(detail, style: AppType.meta(context)),
          ]),
        ),
        AppSpace.gapSm,
        SupStatusDot(label: ok ? 'a2d_auth_ready'.tr : t('غير مربوط', 'Not connected'), tone: ok ? c.kit.ok : c.kit.error),
      ]),
    );
  }
}

/// The channel panel over plain values (the reference's `sheet=test`): which channel ([channels]), whether the server
/// can send through it, what it still misses (for the developer), the message people get and, when the server can
/// send one, a test message to [to].
class AuthChannelCheckView extends StatelessWidget {
  const AuthChannelCheckView({
    super.key,
    required this.name,
    required this.icon,
    required this.ready,
    required this.link,
    required this.onClose,
    this.missing = const [],
    this.channels = const {},
    this.channel,
    this.onChannel,
    this.to,
    this.email = false,
    this.hint,
    this.onSend,
    this.busy = false,
    this.last,
  });

  final String name;
  final IconData icon;
  final bool ready;
  final bool link;
  final List<String> missing;
  final VoidCallback onClose;

  /// id → name; empty = no switch between channels.
  final Map<String, String> channels;
  final String? channel;
  final ValueChanged<String>? onChannel;

  /// Who the test message goes to; null = the server cannot send one.
  final TextEditingController? to;
  final bool email;

  /// A line under the receiver (what a Telegram receiver is).
  final String? hint;
  final VoidCallback? onSend;
  final bool busy;

  /// The last test's answer (the text, whether it arrived).
  final (String, bool)? last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final target = to;
    return SupSheet(
      fill: true,
      title: target == null ? 'a2d_auth_check_title'.tr.replaceAll('{x}', name) : t('إرسال رسالة تجريبية', 'Send a test message'),
      footer: [
        if (target != null)
          AppButton.primary(
            key: const ValueKey('auth.check.send'),
            label: t('إرسال', 'Send'),
            icon: Icons.send_rounded,
            busy: busy,
            onPressed: ready && !busy ? onSend : null,
          ),
        AppButton.secondary(key: const ValueKey('auth.check.close'), label: 'a2d_close'.tr, onPressed: onClose),
      ],
      children: [
        if (channels.length > 1 && channel != null) ...[
          SupSegment<String>(options: channels, value: channel!, onChanged: onChannel),
          AppSpace.gapMd,
        ],
        if (target != null)
          AppField(
            controller: target,
            label: t('أرسل إلى', 'Send to'),
            helper: hint,
            ltr: true,
            keyboard: email ? TextInputType.emailAddress : TextInputType.phone,
          ),
        Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.kit.accent(AppAccent.sky).color.withValues(alpha: .25), width: AppBorder.strong),
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [c.cardBg, c.kit.accent(AppAccent.sky).tint],
            ),
            boxShadow: AppElevation.of(context, 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('شكل الرسالة', 'What the message looks like'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.xxs),
            Text(link ? 'a2d_auth_preview_link'.tr : 'a2d_auth_preview_code'.tr, style: AppType.body(context).copyWith(height: 1.7)),
          ]),
        ),
        AppSpace.gapMd,
        if (last case (final text, final ok))
          SupBanner(tone: ok ? SupBannerTone.ok : SupBannerTone.bad, text: text)
        else
          SupBanner(
            tone: ready ? SupBannerTone.ok : SupBannerTone.warn,
            text: ready ? 'a2d_auth_check_ok'.tr : 'a2d_auth_check_bad'.tr,
          ),
        if (missing.isNotEmpty) ...[
          AppSpace.gapSm,
          Text(t('للمطوّر: ', 'For the developer: ') + missing.join(', '), style: AppType.overline(context)),
        ],
      ],
    );
  }
}
