// lib/features/sessions/teacher/components/guest_link_sheet.dart
//
// "Guest link" for a live session (teacher side, Tea1Course.dc.html?screen=guest). One public link per session: anyone who has it joins the
// room by typing a name (and the link's PIN, when one is set), with or without mic & camera, up to an optional cap.
//
//   showGuestLinkSheet(context, sessionId: …)   → the sheet (loads GET …/guest-link; create / copy / share / QR /
//                                                  settings (mode, cap, PIN) / new link / revoke / guests joined —
//                                                  see GuestLinkApi)
//   GuestLinkBody                                → the pure layout (plain values + callbacks) so it can be tested
//                                                  with expectNoLayoutErrors in every state (test/ui/guest_live_layout_test.dart)
//
// Wrap the entry action in ParentComponent(featureKey: 'live.guest_link') so the super admin can switch it off.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_rules.dart' show clParseInt;
import 'package:flutter_education_app/features/guest/guest_live_api.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;

/// Kill-switch id of the whole feature (teacher action + sheet).
const String kGuestLinkFeatureKey = 'live.guest_link';

Future<void> showGuestLinkSheet(BuildContext context, {required int sessionId, String? sessionName}) =>
    showAppSheet<void>(context, (_) => GuestLinkSheet(sessionId: sessionId, sessionName: sessionName));

// ─────────────────────────────────────────────────────────────────────────────
// Sheet (state + API)
// ─────────────────────────────────────────────────────────────────────────────

class GuestLinkSheet extends StatefulWidget {
  const GuestLinkSheet({super.key, required this.sessionId, this.sessionName});

  final int sessionId;
  final String? sessionName;

  @override
  State<GuestLinkSheet> createState() => _GuestLinkSheetState();
}

class _GuestLinkSheetState extends State<GuestLinkSheet> {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  GuestLink? _link;

  // Draft options (create form, and the settings panel of an existing link).
  bool _canPublish = false;
  final _maxCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  bool _pinEditing = false;
  bool _showQr = false;

  // "Guests joined" list.
  bool _joinsLoading = false;
  String? _joinsError;
  List<GuestJoinRecord> _joins = const [];
  int _joinsTotal = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _maxCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  void _syncDraft(GuestLink? l) {
    _canPublish = l?.canPublish ?? false;
    _maxCtrl.text = l?.maxGuests?.toString() ?? '';
    _pinCtrl.clear(); // the PIN is never sent back: an empty draft means "keep it"
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final l = await GuestLinkApi.load(widget.sessionId);
      if (!mounted) return;
      _syncDraft(l);
      setState(() => _link = l);
      if (l != null) unawaited(_loadJoins());
    } catch (e) {
      if (mounted) setState(() => _error = guestLiveErrorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int? get _draftMax {
    final v = int.tryParse(_maxCtrl.text.trim());
    return (v == null || v <= 0) ? null : v;
  }

  Future<void> _save({required bool rotate, bool clearPin = false}) async {
    if (_busy) return;
    final pin = _pinCtrl.text.trim();
    if (!clearPin && pin.isNotEmpty && !guestPinValid(pin)) {
      appToast('guest_link_pin_invalid'.tr, error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final l = await GuestLinkApi.save(
        widget.sessionId,
        canPublish: _canPublish,
        maxGuests: _draftMax,
        rotate: rotate,
        pin: pin.isEmpty ? null : pin,
        clearPin: clearPin,
      );
      if (!mounted) return;
      _syncDraft(l);
      setState(() {
        _link = l;
        _pinEditing = false;
      });
      appToast(clearPin
          ? 'guest_link_pin_removed'.tr
          : rotate
              ? 'guest_link_rotated'.tr
              : 'guest_link_saved'.tr);
    } catch (e) {
      appToast(guestLiveErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rotate() async {
    if (!await appConfirm(context, message: 'guest_link_rotate_confirm'.tr, confirmLabel: 'guest_link_new'.tr)) return;
    await _save(rotate: true);
  }

  Future<void> _removePin() async {
    if (!await appConfirm(context, message: 'guest_link_pin_remove_confirm'.tr, confirmLabel: 'guest_link_pin_remove'.tr)) {
      return;
    }
    await _save(rotate: false, clearPin: true);
  }

  Future<void> _revoke() async {
    if (!await appConfirm(context, message: 'guest_link_revoke_confirm'.tr, danger: true, confirmLabel: 'guest_link_revoke'.tr)) {
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await GuestLinkApi.revoke(widget.sessionId);
      if (!mounted) return;
      _syncDraft(null);
      setState(() {
        _link = null;
        _pinEditing = false;
        _showQr = false;
        _joins = const [];
        _joinsTotal = 0;
      });
      appToast('guest_link_revoked'.tr);
    } catch (e) {
      appToast(guestLiveErrorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    final url = _link?.url;
    if (url == null) return;
    await Clipboard.setData(ClipboardData(text: url));
    appToast('guest_link_copied'.tr);
  }

  Future<void> _share() async {
    final url = _link?.url;
    if (url == null) return;
    final name = (widget.sessionName ?? '').trim();
    try {
      await SharePlus.instance.share(ShareParams(text: name.isEmpty ? url : '$name\n$url', subject: name.isEmpty ? null : name));
    } catch (_) {
      await _copy(); // desktop browsers without a share sheet
    }
  }

  // ── Guests joined ─────────────────────────────────────────────────────────
  Future<void> _loadJoins() async {
    if (_joinsLoading) return;
    setState(() {
      _joinsLoading = true;
      _joinsError = null;
    });
    try {
      final page = await GuestLinkApi.joins(widget.sessionId);
      if (!mounted) return;
      setState(() {
        _joins = page.items;
        _joinsTotal = page.total;
      });
    } catch (e) {
      if (mounted) setState(() => _joinsError = guestLiveErrorText(e));
    } finally {
      if (mounted) setState(() => _joinsLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) => GuestLinkBody(
        loading: _loading,
        busy: _busy,
        error: _error,
        link: _link,
        canPublish: _canPublish,
        maxGuestsController: _maxCtrl,
        pinController: _pinCtrl,
        subtitle: widget.sessionName,
        pinEditing: _pinEditing,
        showQr: _showQr,
        joinsLoading: _joinsLoading,
        joinsError: _joinsError,
        joins: _joins,
        joinsTotal: _joinsTotal,
        onRetry: _load,
        onCanPublishChanged: (v) => setState(() => _canPublish = v),
        onCreate: () => _save(rotate: false),
        onCopy: _copy,
        onShare: _share,
        onToggleQr: () => setState(() => _showQr = !_showQr),
        onEditPin: () => setState(() {
          _pinEditing = !_pinEditing;
          _pinCtrl.clear();
        }),
        onSaveSettings: () => _save(rotate: false),
        onRemovePin: _removePin,
        onRotate: _rotate,
        onRevoke: _revoke,
        onRefreshJoins: _loadJoins,
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Body (pure layout)
// ─────────────────────────────────────────────────────────────────────────────

/// The sheet from plain values (Tea1Course "guest"): the link with copy · share · QR, its settings (mic and camera,
/// the cap, the PIN), the guests who joined, and New link / Revoke at the bottom.
class GuestLinkBody extends StatelessWidget {
  const GuestLinkBody({
    super.key,
    required this.loading,
    required this.busy,
    required this.error,
    required this.link,
    required this.canPublish,
    required this.maxGuestsController,
    required this.pinController,
    required this.showQr,
    required this.onRetry,
    required this.onCanPublishChanged,
    required this.onCreate,
    required this.onCopy,
    required this.onShare,
    required this.onToggleQr,
    required this.onEditPin,
    required this.onSaveSettings,
    required this.onRemovePin,
    required this.onRotate,
    required this.onRevoke,
    required this.onRefreshJoins,
    this.subtitle,
    this.pinEditing = false,
    this.joinsLoading = false,
    this.joinsError,
    this.joins = const [],
    this.joinsTotal = 0,
  });

  final bool loading;
  final bool busy;
  final String? error;

  /// The session's name under the title.
  final String? subtitle;

  /// Null → no link yet: the create form is shown.
  final GuestLink? link;

  /// Draft options (the create form and the settings of a link); Save shows once they differ from the link's.
  final bool canPublish;
  final TextEditingController maxGuestsController;

  /// New PIN draft; empty keeps the current PIN (if any).
  final TextEditingController pinController;

  /// The link has a PIN and a new one is being typed (the server never sends the PIN back).
  final bool pinEditing;
  final bool showQr;

  /// The guests who joined.
  final bool joinsLoading;
  final String? joinsError;
  final List<GuestJoinRecord> joins;
  final int joinsTotal;

  final VoidCallback onRetry;
  final ValueChanged<bool> onCanPublishChanged;
  final VoidCallback onCreate;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onToggleQr;
  final VoidCallback onEditPin;
  final VoidCallback onSaveSettings;
  final VoidCallback onRemovePin;
  final VoidCallback onRotate;
  final VoidCallback onRevoke;
  final VoidCallback onRefreshJoins;

  /// The loading skeleton's height (three rows).
  static const double _skeletonH = 240;

  /// The QR code's side: big enough for a phone across a classroom table.
  static const double _qrSide = 200;

  bool get _ready => !loading && error == null;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = link;
    return T2Scope(
      child: Builder(
        builder: (context) => ClSheet(
          title: 'guest_link_title'.tr,
          subtitle: subtitle,
          evenFooter: true,
          footer: !_ready
              ? const []
              : l == null
                  ? [
                      AppButton.primary(
                        label: 'guest_link_create'.tr,
                        icon: Icons.add_rounded,
                        size: AppButtonSize.lg,
                        busy: busy,
                        expand: true,
                        onPressed: onCreate,
                      ),
                    ]
                  : [
                      AppButton.secondary(
                        key: const ValueKey('guest_link.rotate'),
                        label: 'guest_link_new'.tr,
                        icon: Icons.autorenew_rounded,
                        size: AppButtonSize.lg,
                        expand: true,
                        onPressed: busy ? null : onRotate,
                      ),
                      AppButton.danger(
                        key: const ValueKey('guest_link.revoke'),
                        label: 'guest_link_revoke'.tr,
                        icon: Icons.close_rounded,
                        dangerOutline: true,
                        size: AppButtonSize.lg,
                        expand: true,
                        onPressed: busy ? null : onRevoke,
                      ),
                    ],
          children: [
            Text(
              t('أي شخص لديه هذا الرابط يمكنه دخول الحصة المباشرة بكتابة اسمه، دون حساب.',
                  'Anyone with this link can enter the live session by typing a name, without an account.'),
              style: AppType.body(context).copyWith(color: c.textMedium),
            ),
            AppSpace.gapMd,
            if (loading)
              const SizedBox(height: _skeletonH, child: AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero))
            else if (error != null)
              AppBanner(
                key: const ValueKey('guest_link.error'),
                icon: Icons.error_outline_rounded,
                text: error!,
                color: c.danger,
                action: IconButton(
                  key: const ValueKey('guest_link.retry'),
                  tooltip: 'retry'.tr,
                  onPressed: onRetry,
                  icon: Icon(Icons.refresh_rounded, color: c.danger),
                ),
              )
            else if (l == null)
              KeyedSubtree(key: const ValueKey('guest_link.create'), child: _settings(context))
            else
              ..._present(context, l),
          ],
        ),
      ),
    );
  }

  List<Widget> _present(BuildContext context, GuestLink l) {
    final c = context.colors;
    return [
      Container(
        key: const ValueKey('guest_link.present'),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
        decoration: BoxDecoration(
          color: c.kit.well,
          borderRadius: AppRadius.controlAll,
          border: Border.all(color: c.kit.line, width: AppBorder.strong),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(children: [
            AppSpace.gapXs,
            Expanded(
              child: Text(
                l.url.replaceFirst(RegExp('^https?://'), ''),
                key: const ValueKey('guest_link.url'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.bodyStrong(context).copyWith(color: AppAreaScope.of(context).ink),
              ),
            ),
            ClBoxButton(key: const ValueKey('guest_link.copy'), icon: Icons.copy_rounded, tooltip: 'guest_link_copy'.tr, onTap: busy ? null : onCopy),
            ClBoxButton(key: const ValueKey('guest_link.share'), icon: Icons.share_outlined, tooltip: 'guest_link_share'.tr, onTap: busy ? null : onShare),
            ClBoxButton(key: const ValueKey('guest_link.qr'), icon: Icons.qr_code_2_rounded, tooltip: 'guest_link_qr'.tr, onTap: busy ? null : onToggleQr),
          ]),
        ),
      ),
      if (showQr) ...[
        AppSpace.gapMd,
        Center(
          child: Container(
            key: const ValueKey('guest_link.qr_image'),
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              // a QR code needs pure white behind it to scan reliably, in dark mode too
              color: Colors.white,
              borderRadius: AppRadius.cardAll,
              border: Border.all(color: c.kit.line, width: AppBorder.hairline),
            ),
            child: QrImageView(data: l.url, version: QrVersions.auto, size: _qrSide, backgroundColor: Colors.white),
          ),
        ),
      ],
      AppSpace.gapMd,
      _settings(context, l: l),
      AppSpace.gapMd,
      _GuestJoins(
        loading: joinsLoading,
        error: joinsError,
        items: joins,
        total: joinsTotal,
        listen: !l.canPublish,
        onRefresh: onRefreshJoins,
      ),
      if (l.createdAt != null) ...[
        AppSpace.gapSm,
        Text('${'guest_link_created'.tr}: ${AppTime.dateTime(l.createdAt!)}', style: AppType.meta(context).copyWith(color: c.textLight)),
      ],
    ];
  }

  int get _max => clParseInt(maxGuestsController.text) ?? 0;

  bool _dirty(GuestLink l) => canPublish != l.canPublish || _max != (l.maxGuests ?? 0) || pinController.text.trim().isNotEmpty;

  Widget _settings(BuildContext context, {GuestLink? l}) => ListenableBuilder(
        listenable: Listenable.merge([maxGuestsController, pinController]),
        builder: (context, _) {
          final hasPin = l?.hasPin ?? false;
          final kept = hasPin && !pinEditing;
          return Column(key: const ValueKey('guest_link.settings_panel'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ClSettingsBox(children: [
              ClToggleRow(
                key: const ValueKey('guest_link.can_publish'),
                title: 'guest_link_can_publish'.tr,
                subtitle: t('عند الإيقاف يشاهدون ويستمعون فقط', 'When off they only watch and listen'),
                value: canPublish,
                onChanged: busy ? null : onCanPublishChanged,
              ),
              ClSettingRow(
                title: t('أقصى عدد للضيوف', 'Most guests'),
                subtitle: 't1_cp_optional'.tr,
                trailing: ClStepper(
                  key: const ValueKey('guest_link.max'),
                  value: _max,
                  step: _max >= 10 ? 5 : 1,
                  text: _max == 0 ? t('بلا حد', 'No limit') : appNumber(_max),
                  label: t('أقصى عدد للضيوف', 'Most guests'),
                  onChanged: busy ? null : (v) => maxGuestsController.text = v <= 0 ? '' : '$v',
                ),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ClSettingRow(
                  title: t('رمز الدخول (PIN)', 'Entry code (PIN)'),
                  subtitle: t('من ${appNumber(4)} إلى ${appNumber(8)} أرقام، اختياري', '4 to 8 digits, optional'),
                  trailing: kept
                      ? const _PinBoxes(key: ValueKey('guest_link.pin_chip'), text: '••••')
                      : _PinInput(key: const ValueKey('guest_link.pin'), controller: pinController, enabled: !busy),
                ),
                if (hasPin)
                  Wrap(spacing: AppSpace.md, children: [
                    ClLink(
                      key: const ValueKey('guest_link.pin_change'),
                      label: pinEditing ? t('الإبقاء على الرمز الحالي', 'Keep the current code') : t('تغيير الرمز', 'Change the code'),
                      onPressed: busy ? null : onEditPin,
                    ),
                    ClLink(
                      key: const ValueKey('guest_link.pin_remove'),
                      label: t('إزالة الرمز', 'Remove the code'),
                      danger: true,
                      onPressed: busy ? null : onRemovePin,
                    ),
                  ]),
              ]),
            ]),
            if (l != null && _dirty(l)) ...[
              AppSpace.gapSm,
              AppButton.primary(
                key: const ValueKey('guest_link.save'),
                label: 'save'.tr,
                icon: Icons.check_rounded,
                busy: busy,
                expand: true,
                onPressed: onSaveSettings,
              ),
            ],
          ]);
        },
      );
}

/// The PIN's digit boxes.
class _PinBoxes extends StatelessWidget {
  const _PinBoxes({super.key, required this.text, this.active});

  final String text;

  /// The box being typed into, null while the field is not focused.
  final int? active;

  static const double _w = 42, _h = 48;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final digits = text.characters.toList();
    final n = active != null && digits.length >= 4 && digits.length < 8 ? digits.length + 1 : (digits.length < 4 ? 4 : digits.length);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < n; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.xs - 2),
          Container(
            width: _w,
            height: _h,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: AppRadius.chipAll,
              border: Border.all(color: i == active ? set.mark : Color.lerp(set.tint, set.mark, .25)!, width: i == active ? AppBorder.focus : AppBorder.strong),
            ),
            child: Text(i < digits.length ? appDigits(digits[i]) : '',
                textScaler: TextScaler.noScaling, style: AppType.section(context).copyWith(fontWeight: FontWeight.w700)),
          ),
        ],
      ]),
    );
  }
}

/// The boxes as a field: 4 to 8 digits.
class _PinInput extends StatefulWidget {
  const _PinInput({super.key, required this.controller, required this.enabled});

  final TextEditingController controller;
  final bool enabled;

  @override
  State<_PinInput> createState() => _PinInputState();
}

class _PinInputState extends State<_PinInput> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([_focus, widget.controller]),
        builder: (context, _) => ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 216),
          child: Stack(children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: ExcludeSemantics(
                child: _PinBoxes(text: widget.controller.text, active: _focus.hasFocus ? widget.controller.text.length : null),
              ),
            ),
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                alwaysIncludeSemantics: true,
                child: Semantics(
                  label: t('رمز الدخول', 'Entry code'),
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _focus,
                    enabled: widget.enabled,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    expands: true,
                    maxLines: null,
                    decoration: const InputDecoration(border: InputBorder.none),
                    onChanged: (v) => GuestLinkDigits.keep(widget.controller, v, max: 8),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );
}

/// Keeps a controller to digits only.
abstract final class GuestLinkDigits {
  static void keep(TextEditingController ctrl, String v, {required int max}) {
    final b = StringBuffer();
    for (final r in v.runes) {
      if (r >= 0x660 && r <= 0x669) b.writeCharCode(r - 0x660 + 0x30);
      if (r >= 0x30 && r <= 0x39) b.writeCharCode(r);
    }
    var d = b.toString();
    if (d.length > max) d = d.substring(0, max);
    if (d == v) return;
    ctrl.value = TextEditingValue(text: d, selection: TextSelection.collapsed(offset: d.length));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Guests joined
// ─────────────────────────────────────────────────────────────────────────────

class _GuestJoins extends StatelessWidget {
  const _GuestJoins({required this.loading, required this.error, required this.items, required this.total, required this.listen, required this.onRefresh});

  final bool loading;
  final String? error;
  final List<GuestJoinRecord> items;
  final int total;

  /// Guests of this link only watch and listen.
  final bool listen;
  final VoidCallback onRefresh;

  /// The panel's skeleton height (two rows).
  static const double _skeletonH = 140;

  static String _when(DateTime d) {
    final day = AppTime.date(d);
    return day == AppTime.date(DateTime.now().toUtc()) ? AppTime.time(d) : '${AppTime.date(d, pattern: 'd MMMM')}${t('، ', ', ')}${AppTime.time(d)}';
  }

  @override
  Widget build(BuildContext context) {
    final count = total > items.length ? total : items.length;
    return Column(key: const ValueKey('guest_link.joins_panel'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Text('${'guest_link_joins'.tr} (${appNumber(count)})',
              style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: context.colors.textDark)),
        ),
        ClBoxButton(
          key: const ValueKey('guest_link.joins_refresh'),
          icon: Icons.refresh_rounded,
          tooltip: 'refresh'.tr,
          onTap: loading ? null : onRefresh,
        ),
      ]),
      if (loading && items.isEmpty)
        const SizedBox(height: _skeletonH, child: AppListSkeleton(items: 2, withAvatar: true, padding: EdgeInsets.zero))
      else if (error != null)
        AppBanner(icon: Icons.wifi_off_rounded, text: error!, color: context.colors.danger)
      else if (items.isEmpty)
        Text('guest_link_joins_empty'.tr, style: AppType.meta(context))
      else
        for (final (i, r) in items.indexed) ...[
          if (i > 0) AppSpace.gapSm,
          Builder(builder: (context) {
            final name = r.name.trim().isEmpty ? 'guest_live_title'.tr : r.name.trim();
            return ClBoxRow(
              lead: AppAvatar(name: name, size: ClBoxButton.side),
              title: name,
              subtitle: [
                if (r.joinedAt != null) t('دخل ${_when(r.joinedAt!)}', 'Joined ${_when(r.joinedAt!)}'),
                if (r.ipMasked != null) '‎${r.ipMasked}‎',
              ].join(t('، ', ', ')),
              trailing: [if (listen) ClQuietTag(t('مستمع', 'Listener'))],
            );
          }),
        ],
    ]);
  }
}
