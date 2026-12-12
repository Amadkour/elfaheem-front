// lib/features/admin/admin_content_page.dart
//
// Admin: everything the public "About us" and "Terms & conditions" screens show.
//
//   About us   identity (name · tagline · mission/motivation · logo)
//              stats banner · team (with photos) · contact channels
//   Privacy & terms   the Privacy policy and the Terms of service users read (D-308, admin_legal_page.dart)
//   Terms (older apps) version / last-updated + the accordion sections that installed app versions still read;
//              saving the Terms of service in "Privacy & terms" replaces them
//
// Every list can be added to, edited (AR + EN), shown/hidden with one tap,
// deleted and re-ordered by dragging.  Same look as admin_required_documents_page.
//
// Reads : GET  /api/v1/admin/content/about | /terms          (raw, both languages)
// Writes: POST/PATCH/DELETE /api/v1/app-content/...          (existing router)
// Order : POST /api/v1/admin/content/{stats|team|contacts|sections}/reorder
// Photos: POST /api/v1/app-content/about/info/logo · /about/team/{id}/image
//         (needs the `image_picker` package — see _pickImage)
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/app_buttons.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'adm_frame.dart' show AdmMenuItem, AdmTableMenu;
import 'admin_common.dart';
import 'admin_legal_page.dart' show AdminLegalPanel, LegalVersionsCard;
import 'cfg_common.dart';
import 'admin_premium_widgets.dart';
import 'package:flutter_education_app/design/app_image_cropper.dart';
import 'package:flutter_education_app/design/app_kit.dart'
    show AppListSkeleton, AppRefresh, AppSpace, appErrorMessage, AppHeroStat, AppSwitch, AppIconButton, AppButtonSize, AppTone, AppDashSize, AppWidth, AppRoleAccent;
import 'package:flutter_education_app/features/profile/about/about_and_terms_screen.dart' show AboutScreen;
import 'sup/sup_parts_e.dart';
import 'sup/sup_parts_e_site.dart' show SupPersonTile;
import 'package:flutter_education_app/design/app_side_sheet.dart' show AppSheetMode;
import 'sup/sup_kit.dart';

// ═════════════════════════════════════════════════════════════════════════════
//  icons · contact types · quick-start presets
// ═════════════════════════════════════════════════════════════════════════════

/// icon_name (stored in the DB) → icon. Use the same map in the public About /
/// Terms screens so users see the icon the admin picked.
const Map<String, IconData> kContentIcons = {
  'star': Icons.star_rounded,
  'rocket_launch': Icons.rocket_launch_rounded,
  'lightbulb': Icons.lightbulb_rounded,
  'school': Icons.school_rounded,
  'groups': Icons.groups_rounded,
  'verified': Icons.verified_rounded,
  'security': Icons.security_rounded,
  'support_agent': Icons.support_agent_rounded,
  'devices': Icons.devices_rounded,
  'speed': Icons.speed_rounded,
  'workspace_premium': Icons.workspace_premium_rounded,
  'favorite': Icons.favorite_rounded,
  'insights': Icons.insights_rounded,
  'language': Icons.language_rounded,
  'menu_book': Icons.menu_book_rounded,
  'quiz': Icons.quiz_rounded,
  'play_circle': Icons.play_circle_rounded,
  'emoji_events': Icons.emoji_events_rounded,
  'bolt': Icons.bolt_rounded,
  'public': Icons.public_rounded,
  'schedule': Icons.schedule_rounded,
  'payments': Icons.payments_rounded,
  'gavel': Icons.gavel_rounded,
  'description': Icons.description_rounded,
  'policy': Icons.policy_rounded,
  'privacy_tip': Icons.privacy_tip_rounded,
  'lock': Icons.lock_rounded,
  'handshake': Icons.handshake_rounded,
  'gpp_good': Icons.gpp_good_rounded,
  'flag': Icons.flag_rounded,
};

IconData contentIcon(String? name) => kContentIcons[name] ?? Icons.star_rounded;

/// ContactInfo.type values the public screen understands.
const Map<String, IconData> kContactTypes = {
  'email': Icons.email_rounded,
  'phone': Icons.phone_rounded,
  'whatsapp': Icons.chat_rounded,
  'telegram': Icons.send_rounded,
  'website': Icons.language_rounded,
  'facebook': Icons.facebook_rounded,
  'instagram': Icons.camera_alt_rounded,
  'youtube': Icons.smart_display_rounded,
  'address': Icons.location_on_rounded,
};

IconData contactIcon(String? type) => kContactTypes[type] ?? Icons.link_rounded;

class _Preset {
  const _Preset(this.ar, this.en, this.icon);

  final String ar, en, icon;
}

// Data (stored in both languages), not translation keys.
const _termsPresets = [
  _Preset('قبول الشروط', 'Acceptance of terms', 'gavel'),
  _Preset('سياسة الخصوصية', 'Privacy policy', 'privacy_tip'),
  _Preset('سياسة الاسترداد', 'Refund policy', 'payments'),
  _Preset('قواعد الاستخدام', 'User conduct', 'policy'),
  _Preset('الملكية الفكرية', 'Intellectual property', 'lock'),
  _Preset('حماية الحساب', 'Account security', 'security'),
];

const _statPresets = [
  _Preset('طالب مسجّل', 'Registered students', 'groups'),
  _Preset('معلم معتمد', 'Certified teachers', 'verified'),
  _Preset('دورة تعليمية', 'Courses', 'menu_book'),
  _Preset('ساعة محتوى', 'Hours of content', 'schedule'),
];

// ═════════════════════════════════════════════════════════════════════════════
//  page
// ═════════════════════════════════════════════════════════════════════════════

class AdminContentPage extends StatefulWidget {
  const AdminContentPage({super.key, this.initialTab = 0});

  /// The tab to open on: 0 About us · 1 Privacy & terms · 2 older versions.
  final int initialTab;

  @override
  State<AdminContentPage> createState() => _AdminContentPageState();
}

class _AdminContentPageState extends State<AdminContentPage> {
  static const _read = '/api/v1/admin/content';
  static const _write = '/api/v1/app-content';

  final _api = ApiClient();

  late int _tab = widget.initialTab; // 0 = about · 1 = privacy & terms (D-308) · 2 = the older terms sections
  bool _loading = true;
  Object? _error;
  String? _uploading; // path of the running upload

  Map<String, dynamic>? _info;
  List<Map<String, dynamic>> _stats = [], _team = [], _contacts = [];
  Map<String, dynamic>? _meta;
  List<Map<String, dynamic>> _sections = [];

  /// The replaced versions of the two documents, once the older-versions tab read them.
  int _oldVersions = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ── data ───────────────────────────────────────────────────────────────────
  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final got = await Future.wait([_api.get('$_read/about'), _api.get('$_read/terms')]);
      final a = asMap(got[0]);
      final t = asMap(got[1]);
      _info = a['info'] is Map ? asMap(a['info']) : null;
      _stats = asMapList(a['stats']);
      _team = asMapList(a['team']);
      _contacts = asMapList(a['contacts']);
      _meta = t['meta'] is Map ? asMap(t['meta']) : null;
      _sections = asMapList(t['sections']);
      _error = null;
    } catch (e) {
      // a failed refresh keeps what is on screen
      if (_info == null && _sections.isEmpty && _team.isEmpty) {
        _error = ApiException.from(e);
      } else {
        toast(appErrorMessage(e), error: true);
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _run(Future<dynamic> Function() job, {String? ok}) async {
    try {
      await job();
      if (ok != null) toast(ok.tr);
      await _load(silent: true);
    } catch (e) {
      toast(appErrorMessage(e), error: true);
    }
  }

  /// Create (existing == null) or update one row of a list.
  Future<void> _upsert(String path, Map<String, dynamic>? existing, Map<String, dynamic> body) =>
      _run(
            () => existing == null
            ? _api.post('$_write$path', body: body)
            : _api.patch('$_write$path/${existing['id']}', body: body),
        ok: 'content_saved',
      );

  Future<void> _toggleActive(String path, Map<String, dynamic> row) async {
    final v = !asBool(row['is_active'], true);
    try {
      await _api.patch('$_write$path/${row['id']}', body: {'is_active': v});
      if (mounted) setState(() => row['is_active'] = v);
    } catch (e) {
      toast(appErrorMessage(e), error: true);
    }
  }

  Future<void> _delete(String path, Map<String, dynamic> row, String confirmKey) async {
    final ok = await confirm(context,
        message: confirmKey.tr, confirmLabel: 'delete'.tr, danger: true);
    if (!ok) return;
    await _run(() => _api.delete('$_write$path/${row['id']}'), ok: 'content_deleted');
  }

  Future<void> _reorder(String kind, List<Map<String, dynamic>> list, int from, int to) async {
    if (to > from) to--;
    final it = list.removeAt(from);
    list.insert(to, it);
    setState(() {});
    try {
      await _api.post('$_read/$kind/reorder', body: {'ids': list.map((e) => e['id']).toList()});
    } catch (e) {
      toast(appErrorMessage(e), error: true);
      _load(silent: true);
    }
  }

  /// Gallery → bytes → multipart. Swap this one function if the project already
  /// uses another picker (file_picker, …); only the bytes + file name matter.
  Future<void> _pickImage(String path) async {
    final ({Uint8List bytes, String name})? img;
    try {
      final x = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 88);
      if (x == null || !mounted) return;
      final bytes = await x.readAsBytes();
      if (!mounted) return;
      img = await cropImageWithName(context, bytes, x.name);
    } catch (e) {
      toast(appErrorMessage(e), error: true);
      return;
    }
    if (img == null || !mounted) return;
    setState(() => _uploading = path);
    try {
      final bytes = img.bytes;
      await _api.postMultipart(
        '$_write$path',
        fields: const {},
        fileField: 'file',
        fileName: img.name,
        fileBytes: bytes,
      );
      toast('content_photo_saved'.tr);
      await _load(silent: true);
    } catch (e) {
      toast(appErrorMessage(e), error: true);
    }
    if (mounted) setState(() => _uploading = null);
  }

  Future<void> _removeTeamPhoto(Map<String, dynamic> m) async {
    await _run(() => _api.delete('$_write/about/team/${m['id']}/image'), ok: 'content_photo_removed');
  }

  // ── forms ──────────────────────────────────────────────────────────────────
  Future<void> _form(
      _FormCfg cfg, {
        Map<String, dynamic>? item,
        required String path,
        int? nextOrder,
        bool single = false, // singleton rows (about info / terms meta): always PATCH, no id
      }) async {
    final body = await showAdminSheet<Map<String, dynamic>>(
        context, mode: AppSheetMode.side, (ctx) => _EntityForm(cfg: cfg, item: item));
    if (body == null) return;
    if (single) {
      await _run(() => _api.patch('$_write$path', body: body), ok: 'content_saved');
      return;
    }
    if (item == null && nextOrder != null) body['order'] = nextOrder;
    await _upsert(path, item, body);
  }

  // ── helpers ────────────────────────────────────────────────────────────────
  bool get _ar => AppConfig.lang == 'ar';

  String _loc(Map<String, dynamic>? m, String base) {
    final ar = asStr(m?['${base}_ar']);
    final en = asStr(m?['${base}_en']);
    return _ar ? (ar.isEmpty ? en : ar) : (en.isEmpty ? ar : en);
  }

  String _other(Map<String, dynamic>? m, String base) {
    final ar = asStr(m?['${base}_ar']);
    final en = asStr(m?['${base}_en']);
    return _ar ? en : ar;
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  building blocks
  // ═══════════════════════════════════════════════════════════════════════════

  // ═══════════════════════════════════════════════════════════════════════════
  //  building blocks (the reference's SupSite "legal" screen)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _networkImage(String url, double size, Widget fallback, {double radius = AppRadius.tile}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
    );
  }

  /// A labelled box showing a value (the reference's `.su-field`); a tap opens the form that edits it in both languages.
  Widget _valueBox(String label, Widget child, {required VoidCallback onTap, double minHeight = AppTouch.primary}) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(label, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
      const SizedBox(height: AppSpace.xs),
      Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.controlAll,
          side: BorderSide(color: c.divider, width: AppBorder.strong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            alignment: minHeight > AppTouch.primary ? AlignmentDirectional.topStart : AlignmentDirectional.centerStart,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
            child: child,
          ),
        ),
      ),
    ]);
  }

  /// The row menu of an editable list item: edit, show / hide, (extra), move, delete.
  Widget _rowMenu({
    required String path,
    required Map<String, dynamic> data,
    required String deleteKey,
    required VoidCallback onEdit,
    VoidCallback? onEarlier,
    VoidCallback? onLater,
    List<(String, IconData, VoidCallback)> extra = const [],
  }) {
    final active = asBool(data['is_active'], true);
    final items = <(String, IconData, VoidCallback)>[
      ('btn_edit'.tr, Icons.edit_outlined, onEdit),
      ...extra,
      if (onEarlier != null) ('a2e_site_move_earlier'.tr, Icons.arrow_upward_rounded, onEarlier),
      if (onLater != null) ('a2e_site_move_later'.tr, Icons.arrow_downward_rounded, onLater),
      (active ? 'a2e_site_hide'.tr : 'a2e_site_show'.tr, active ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          () => _toggleActive(path, data)),
      ('delete'.tr, Icons.delete_outline_rounded, () => _delete(path, data, deleteKey)),
    ];
    return PopupMenuButton<int>(
      tooltip: 'a2e_site_more'.tr,
      icon: Icon(Icons.more_vert_rounded, size: AppIconSize.md, color: context.colors.textMedium),
      onSelected: (i) => items[i].$3(),
      itemBuilder: (_) => [
        for (var i = 0; i < items.length; i++)
          PopupMenuItem(
            value: i,
            child: Row(children: [
              Icon(items[i].$2, size: AppIconSize.md),
              const SizedBox(width: AppSpace.sm),
              Flexible(child: Text(items[i].$1)),
            ]),
          ),
      ],
    );
  }

  /// One editable row of a list: [leading], the title and value, the shown switch and the menu. Long-press drags it.
  Widget _listRow({
    required String kind,
    required int index,
    required int count,
    required Map<String, dynamic> data,
    required Widget leading,
    required String title,
    String? subtitle,
    bool ltrSubtitle = false,
    required String path,
    required String deleteKey,
    required VoidCallback onEdit,
    required List<Map<String, dynamic>> list,
  }) {
    final c = context.colors;
    final active = asBool(data['is_active'], true);
    return ReorderableDelayedDragStartListener(
      key: ValueKey('$kind-${data['id']}'),
      index: index,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onEdit,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            decoration: BoxDecoration(
              border: index == count - 1 ? null : Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
            ),
            child: Row(children: [
              Opacity(opacity: active ? 1 : .55, child: leading),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Opacity(
                  opacity: active ? 1 : .55,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                    if (subtitle != null && subtitle.isNotEmpty)
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: ltrSubtitle ? TextDirection.ltr : null,
                          textAlign: TextAlign.start,
                          style: AppType.meta(context)),
                  ]),
                ),
              ),
              AppSwitch(value: active, onChanged: (_) => _toggleActive(path, data)),
              _rowMenu(
                path: path,
                data: data,
                deleteKey: deleteKey,
                onEdit: onEdit,
                onEarlier: index == 0 ? null : () => _reorder(kind, list, index, index - 1),
                onLater: index == count - 1 ? null : () => _reorder(kind, list, index, index + 2),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// A card holding one editable list: the title, Add at the end, the rows (long-press to drag), or the empty line.
  Widget _listCard({
    required String title,
    required String hintKey,
    required String addLabel,
    required VoidCallback onAdd,
    required String kind,
    required List<Map<String, dynamic>> items,
    required Widget Function(int index, Map<String, dynamic> row) row,
  }) {
    final c = context.colors;
    return SupBox(
      title: title,
      trailing: AppButton.secondary(label: addLabel, icon: Icons.add_rounded, size: AppButtonSize.sm, onPressed: onAdd),
      children: [
        if (items.isEmpty)
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.tile),
            onTap: onAdd,
            child: Container(
              padding: const EdgeInsets.all(AppSpace.lg),
              decoration: BoxDecoration(
                color: c.inputBg,
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: Border.all(color: c.divider, width: AppBorder.hairline),
              ),
              child: Text(hintKey.tr, textAlign: TextAlign.center, style: AppType.meta(context)),
            ),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: items.length,
            onReorder: (a, b) => _reorder(kind, items, a, b),
            itemBuilder: (_, i) => row(i, items[i]),
          ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  About tab
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _identityCard() {
    final c = context.colors;
    final info = _info;
    final logo = asStr(info?['logo_url']);
    final splashLogo = asStr(info?['splash_logo_url']);
    final mission = _loc(info, 'mission');
    final footer = _loc(info, 'splash_footer');
    final uploading = _uploading == '/about/info/logo';
    final uploadingSplash = _uploading == '/about/info/splash-logo';
    final role = c.kit.role(AppRoleAccent.superAdmin);

    final logoBox = Container(
      width: AppDashSize.disc,
      height: AppDashSize.disc,
      decoration: BoxDecoration(color: role.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: uploading
          ? Center(child: Icon(Icons.cloud_upload_rounded, size: AppIconSize.lg, color: role.ink))
          : logo.isNotEmpty
              ? _networkImage(logo, AppDashSize.disc, Icon(Icons.broken_image_rounded, color: c.textLight))
              : Icon(Icons.school_rounded, size: AppIconSize.xl, color: role.ink),
    );

    void edit() => _form(_aboutCfg, item: info, path: '/about/info', single: true);
    return SupBox(
      title: 'a2e_site_identity'.tr,
      trailing: AdmTableMenu(items: [
        AdmMenuItem(icon: Icons.edit_outlined, label: 'btn_edit'.tr, onTap: edit),
        if (!uploading) AdmMenuItem(icon: Icons.add_photo_alternate_outlined, label: 'content_upload_logo'.tr, onTap: () => _pickImage('/about/info/logo')),
        if (!uploadingSplash)
          AdmMenuItem(icon: Icons.wallpaper_rounded, label: 'content_upload_splash_logo'.tr, onTap: () => _pickImage('/about/info/splash-logo')),
        if (splashLogo.isNotEmpty && !uploadingSplash)
          AdmMenuItem(
              icon: Icons.hide_image_outlined,
              label: 'content_remove_splash_logo'.tr,
              onTap: () => _run(() => _api.delete('$_write/about/info/splash-logo'), ok: 'content_photo_removed')),
      ]),
      children: [
        if (info == null)
          _valueBox('a2e_site_mission'.tr, Text('content_not_set'.tr, style: AppType.label(context).copyWith(color: c.textLight)), onTap: edit)
        else ...[
          Row(children: [
            logoBox,
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_loc(info, 'name'), style: AppType.section(context).copyWith(color: c.textDark)),
                if (_loc(info, 'tagline').isNotEmpty) Text(_loc(info, 'tagline'), style: AppType.meta(context)),
              ]),
            ),
          ]),
          const SizedBox(height: AppSpace.sm),
          _valueBox(
            'a2e_site_mission'.tr,
            Text(mission.isEmpty ? 'content_not_set'.tr : mission, style: AppType.body(context).copyWith(color: c.textDark, height: 1.7)),
            onTap: edit,
            minHeight: AppSpace.xxxl + AppSpace.lg + AppSpace.xxs,
          ),
          const SizedBox(height: AppSpace.sm),
          _valueBox(
            'a2e_site_splash_line'.tr,
            Row(children: [
              if (uploadingSplash)
                Icon(Icons.cloud_upload_rounded, size: AppIconSize.md, color: c.primary)
              else if (splashLogo.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppSpace.xxxl + AppSpace.xl, maxHeight: AppIconSize.lg),
                  child: Image.network(splashLogo, height: AppIconSize.lg, fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Icon(Icons.broken_image_rounded, size: AppIconSize.md, color: c.textLight)),
                ),
              if (uploadingSplash || splashLogo.isNotEmpty) const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Text(footer.isEmpty ? 'content_splash_footer_empty'.tr : footer,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: AppType.body(context).copyWith(color: footer.isEmpty ? c.textLight : c.textDark)),
              ),
            ]),
            onTap: edit,
          ),
        ],
      ],
    );
  }

  Widget _contactsCard() => _listCard(
        title: 'a2e_site_contacts'.tr,
        hintKey: 'content_contacts_hint',
        addLabel: 'a2e_site_add'.tr,
        kind: 'contacts',
        items: _contacts,
        onAdd: () => _form(_contactCfg, path: '/about/contacts', nextOrder: _contacts.length + 1),
        row: (i, k) => _listRow(
          kind: 'contacts',
          index: i,
          count: _contacts.length,
          list: _contacts,
          data: k,
          path: '/about/contacts',
          deleteKey: 'content_delete_contact',
          onEdit: () => _form(_contactCfg, item: k, path: '/about/contacts'),
          leading: SupGlyph(contactIcon(k['type'] as String?), tone: AppTone.info),
          title: _loc(k, 'label').isEmpty ? 'content_type_${asStr(k['type'])}'.tr : _loc(k, 'label'),
          subtitle: asStr(k['value']),
          ltrSubtitle: true,
        ),
      );

  Widget _statsCard() => _listCard(
        title: 'a2e_site_about_numbers'.tr,
        hintKey: 'content_stats_hint',
        addLabel: 'a2e_site_add'.tr,
        kind: 'stats',
        items: _stats,
        onAdd: () => _form(_statCfg, path: '/about/stats', nextOrder: _stats.length + 1),
        row: (i, st) {
          final c = context.colors;
          final k = c.kit.role(AppRoleAccent.superAdmin);
          return _listRow(
            kind: 'stats',
            index: i,
            count: _stats.length,
            list: _stats,
            data: st,
            path: '/about/stats',
            deleteKey: 'content_delete_stat',
            onEdit: () => _form(_statCfg, item: st, path: '/about/stats'),
            leading: Container(
              constraints: const BoxConstraints(minWidth: AppDashSize.ringSm, minHeight: AppDashSize.ringSm),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
              decoration: BoxDecoration(color: k.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
              child: Text(_loc(st, 'value'), textDirection: TextDirection.ltr, style: AppType.label(context).copyWith(color: k.ink, fontWeight: FontWeight.w700)),
            ),
            title: _loc(st, 'label'),
            subtitle: _other(st, 'label'),
          );
        },
      );

  Widget _teamCard() {
    return LayoutBuilder(builder: (context, box) {
      return SupBox(
        title: 'a2e_site_team'.tr,
        trailing: AppButton.secondary(
          label: 'a2e_site_new_member'.tr,
          icon: Icons.add_rounded,
          size: AppButtonSize.sm,
          onPressed: () => _form(_teamCfg, path: '/about/team', nextOrder: _team.length + 1),
        ),
        children: [
          if (_team.isEmpty)
            Text('content_team_hint'.tr, style: AppType.meta(context))
          else
            LayoutBuilder(
              builder: (context, inner) => supGridOf(
                inner.maxWidth,
                [for (var i = 0; i < _team.length; i++) _member(i, _team[i])],
                min: AppWidth.chip - AppSpace.lg,
                max: 4,
                gap: AppSpace.sm,
              ),
            ),
        ],
      );
    });
  }

  Widget _member(int i, Map<String, dynamic> m) {
    final c = context.colors;
    final photo = asStr(m['image_url']);
    final path = '/about/team/${m['id']}/image';
    final busy = _uploading == path;
    final emoji = asStr(m['emoji']);
    final k = c.kit.role(AppRoleAccent.superAdmin);
    Widget? avatar;
    if (busy) {
      avatar = DecoratedBox(
        decoration: BoxDecoration(color: k.tint, shape: BoxShape.circle),
        child: Icon(Icons.cloud_upload_rounded, size: AppIconSize.md, color: k.ink),
      );
    } else if (photo.isNotEmpty) {
      avatar = ClipOval(
        child: Image.network(photo, fit: BoxFit.cover, errorBuilder: (_, _, _) => Icon(Icons.person_rounded, color: c.textLight)),
      );
    } else if (emoji.isNotEmpty) {
      avatar = DecoratedBox(
        decoration: BoxDecoration(color: k.tint, shape: BoxShape.circle),
        child: Center(child: Text(emoji, style: AppType.section(context))),
      );
    }
    return SupPersonTile(
      key: ValueKey('team-${m['id']}'),
      name: _loc(m, 'name'),
      role: _loc(m, 'role'),
      photo: avatar,
      hidden: !asBool(m['is_active'], true),
      onTap: () => _form(_teamCfg, item: m, path: '/about/team'),
      menu: _rowMenu(
        path: '/about/team',
        data: m,
        deleteKey: 'content_delete_member',
        onEdit: () => _form(_teamCfg, item: m, path: '/about/team'),
        onEarlier: i == 0 ? null : () => _reorder('team', _team, i, i - 1),
        onLater: i == _team.length - 1 ? null : () => _reorder('team', _team, i, i + 2),
        extra: [
          ('content_upload_photo'.tr, Icons.add_a_photo_outlined, () { if (!busy) _pickImage(path); }),
          if (photo.isNotEmpty) ('content_remove_photo'.tr, Icons.hide_image_outlined, () => _removeTeamPhoto(m)),
        ],
      ),
    );
  }

  Widget _aboutTab() => ListView(
        padding: SupPage.bodyPadding(context),
        children: [
          LayoutBuilder(builder: (context, box) {
            if (box.maxWidth < AppWidth.form.max + AppSpace.xxl) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _identityCard(),
                AppSpace.gapMd,
                _contactsCard(),
              ]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _identityCard()),
              AppSpace.gapMd,
              Expanded(child: _contactsCard()),
            ]);
          }),
          AppSpace.gapMd,
          _teamCard(),
          AppSpace.gapMd,
          _statsCard(),
        ],
      );

  // ═══════════════════════════════════════════════════════════════════════════
  //  Older versions tab: the terms sections installed (older) app versions read
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _oldTab() {
    final meta = _meta;
    final dateAr = asStr(meta?['last_updated_ar']);
    final dateEn = asStr(meta?['last_updated_en']);
    final date = _ar ? (dateAr.isEmpty ? dateEn : dateAr) : (dateEn.isEmpty ? dateAr : dateEn);
    final version = asStr(meta?['version']);
    return ListView(
      padding: SupPage.bodyPadding(context),
      children: [
        LegalVersionsCard(onCount: (n) => setState(() => _oldVersions = n)),
        SupNote(
          tone: AppTone.warning,
          icon: Icons.history_rounded,
          text: t('هذه الأقسام تقرؤها إصدارات التطبيق القديمة فقط. الشروط التي يراها المستخدمون الآن في تبويب «الخصوصية والشروط»، وحفظها هناك يستبدل هذه الأقسام.',
              'Only older app versions read these sections. The terms users see now are in the Privacy & terms tab, and saving them there replaces these sections.'),
          action: AppButton.secondary(label: t('فتح', 'Open'), size: AppButtonSize.sm, onPressed: () => setState(() => _tab = 1)),
        ),
        AppSpace.gapMd,
        SupBox(
          title: 'a2e_site_old_title'.tr,
          trailing: AppIconButton(
            tooltip: 'btn_edit'.tr,
            icon: Icons.edit_outlined,
            onPressed: () => _form(_metaCfg, item: meta, path: '/terms/meta', single: true),
          ),
          children: [
            SupRow(last: true, children: [
              const SupGlyph(Icons.update_rounded, tone: AppTone.gold),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(meta == null ? 'content_not_set'.tr : trp('content_version_n', {'v': version.isEmpty ? '—' : version}),
                      style: AppType.row(context).copyWith(fontWeight: FontWeight.w600)),
                  if (date.isNotEmpty) Text(date, style: AppType.meta(context)),
                ]),
              ),
            ]),
          ],
        ),
        AppSpace.gapMd,
        _listCard(
          title: 'content_sections'.tr,
          hintKey: 'content_sections_hint',
          addLabel: 'a2e_site_add'.tr,
          kind: 'sections',
          items: _sections,
          onAdd: () => _form(_sectionCfg, path: '/terms/sections', nextOrder: _sections.length + 1),
          row: (i, sec) => _listRow(
            kind: 'sections',
            index: i,
            count: _sections.length,
            list: _sections,
            data: sec,
            path: '/terms/sections',
            deleteKey: 'content_delete_section',
            onEdit: () => _form(_sectionCfg, item: sec, path: '/terms/sections'),
            leading: SupGlyph(contentIcon(sec['icon_name'] as String?), tone: AppTone.neutral),
            title: _loc(sec, 'title'),
            subtitle: _loc(sec, 'body'),
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  build
  // ═══════════════════════════════════════════════════════════════════════════

  void _previewAbout() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen(canAsk: false)));

  @override
  Widget build(BuildContext context) {
    context.watch<LangProvider>(); // whole page re-translates when the language changes

    final ready = !_loading && _error == null;
    Widget body;
    if (_loading) {
      body = const AppListSkeleton();
    } else if (_error != null) {
      body = cfgErrorState(_error, onRetry: _load);
    } else {
      body = SupTabStack(index: _tab, children: [
        AppRefresh(onRefresh: () => _load(silent: true), child: _aboutTab()),
        ListView(padding: SupPage.bodyPadding(context), children: const [AdminLegalPanel()]),
        AppRefresh(onRefresh: () => _load(silent: true), child: _oldTab()),
      ]);
    }

    return SupPage(
        kicker: 'a2_legal_kicker'.tr, headline: 'a2_legal_head'.tr, line: 'a2_legal_line'.tr,
        title: t('من نحن والشروط', 'About & terms'),
        width: AppWidth.wide,
        ride: true,
        onRefresh: () => _load(silent: _info != null),
        actions: [
          SupHeroButton(key: const ValueKey('content.preview_about'), label: 'a2e_site_preview_about'.tr, icon: Icons.visibility_outlined, onTap: _previewAbout),
        ],
        stats: ready
            ? [
                AppHeroStat(value: '2', label: 'a2e_site_stat_docs'.tr),
                AppHeroStat(value: '${_team.length}', label: 'a2e_site_stat_team'.tr),
                AppHeroStat(value: '${_contacts.length}', label: 'a2e_site_stat_contacts'.tr),
                AppHeroStat(value: '${_oldVersions > 0 ? _oldVersions : _sections.length}', label: 'a2e_site_stat_old'.tr),
              ]
            : const [],
        tabs: [
          supTab('content_tab_about'.tr),
          supTab(t('الخصوصية والشروط', 'Privacy & terms')),
          supTab('a2e_site_tab_old'.tr),
        ],
        tab: _tab,
        onTab: (i) => setState(() => _tab = i),
        body: body,
      );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  form configuration
// ═════════════════════════════════════════════════════════════════════════════

class _FieldSpec {
  const _FieldSpec(this.key, this.labelKey, {this.ltr = false, this.lines = 1, this.required = false});

  final String key;
  final String labelKey;
  final bool ltr;
  final int lines;
  final bool required;
}

class _FormCfg {
  const _FormCfg({
    required this.newKey,
    required this.editKey,
    required this.fields,
    this.icons,
    this.defaultIcon = 'star',
    this.presets = const [],
    this.presetKeyAr,
    this.presetKeyEn,
    this.contactTypes = false,
    this.hasActive = true,
  });

  final String newKey, editKey;
  final List<_FieldSpec> fields;

  /// Show the icon picker (writes `icon_name`).
  final Map<String, IconData>? icons;
  final String defaultIcon;

  /// Quick-start chips: which two fields a preset fills.
  final List<_Preset> presets;
  final String? presetKeyAr, presetKeyEn;

  /// Show the contact-type picker (writes `type` + `icon_name`).
  final bool contactTypes;

  /// Show the visible/hidden switch.
  final bool hasActive;
}

const _aboutCfg = _FormCfg(
  newKey: 'content_edit_identity',
  editKey: 'content_edit_identity',
  hasActive: false,
  fields: [
    _FieldSpec('name_ar', 'content_f_name_ar', required: true),
    _FieldSpec('name_en', 'content_f_name_en', ltr: true),
    _FieldSpec('tagline_ar', 'content_f_tagline_ar'),
    _FieldSpec('tagline_en', 'content_f_tagline_en', ltr: true),
    _FieldSpec('mission_ar', 'content_f_mission_ar', lines: 4),
    _FieldSpec('mission_en', 'content_f_mission_en', lines: 4, ltr: true),
    _FieldSpec('splash_footer_ar', 'content_f_splash_footer_ar'),
    _FieldSpec('splash_footer_en', 'content_f_splash_footer_en', ltr: true),
  ],
);

const _statCfg = _FormCfg(
  newKey: 'content_new_stat',
  editKey: 'content_edit_stat',
  presets: _statPresets,
  presetKeyAr: 'label_ar',
  presetKeyEn: 'label_en',
  fields: [
    _FieldSpec('value_ar', 'content_f_value_ar', required: true),
    _FieldSpec('value_en', 'content_f_value_en', ltr: true),
    _FieldSpec('label_ar', 'content_f_label_ar', required: true),
    _FieldSpec('label_en', 'content_f_label_en', ltr: true),
  ],
);

const _teamCfg = _FormCfg(
  newKey: 'content_new_member',
  editKey: 'content_edit_member',
  fields: [
    _FieldSpec('name_ar', 'content_f_name_ar', required: true),
    _FieldSpec('name_en', 'content_f_name_en', ltr: true),
    _FieldSpec('role_ar', 'content_f_role_ar', required: true),
    _FieldSpec('role_en', 'content_f_role_en', ltr: true),
    _FieldSpec('emoji', 'content_f_emoji'),
  ],
);

const _contactCfg = _FormCfg(
  newKey: 'content_new_contact',
  editKey: 'content_edit_contact',
  contactTypes: true,
  fields: [
    _FieldSpec('value', 'content_f_value', ltr: true, required: true),
    _FieldSpec('label_ar', 'content_f_label_ar'),
    _FieldSpec('label_en', 'content_f_label_en', ltr: true),
  ],
);

const _metaCfg = _FormCfg(
  newKey: 'content_edit_version',
  editKey: 'content_edit_version',
  hasActive: false,
  fields: [
    _FieldSpec('version', 'content_f_version', ltr: true),
    _FieldSpec('last_updated_ar', 'content_f_updated_ar'),
    _FieldSpec('last_updated_en', 'content_f_updated_en', ltr: true),
  ],
);

const _sectionCfg = _FormCfg(
  newKey: 'content_new_section',
  editKey: 'content_edit_section',
  icons: kContentIcons,
  defaultIcon: 'description',
  presets: _termsPresets,
  presetKeyAr: 'title_ar',
  presetKeyEn: 'title_en',
  fields: [
    _FieldSpec('title_ar', 'content_f_title_ar', required: true),
    _FieldSpec('title_en', 'content_f_title_en', ltr: true),
    _FieldSpec('body_ar', 'content_f_body_ar', lines: 6, required: true),
    _FieldSpec('body_en', 'content_f_body_en', lines: 6, ltr: true),
  ],
);

// ═════════════════════════════════════════════════════════════════════════════
//  add / edit form (bottom sheet)
// ═════════════════════════════════════════════════════════════════════════════

/// Owns its controllers, so they are disposed only after the sheet's closing
/// animation. Pops with the request body, or null when dismissed.
class _EntityForm extends StatefulWidget {
  const _EntityForm({required this.cfg, this.item});

  final _FormCfg cfg;
  final Map<String, dynamic>? item;

  @override
  State<_EntityForm> createState() => _EntityFormState();
}

class _EntityFormState extends State<_EntityForm> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c;
  late String _icon;
  late String _type;
  late bool _active;

  bool get _isNew => widget.item == null;

  @override
  void initState() {
    super.initState();
    final d = widget.item;
    _c = {
      for (final f in widget.cfg.fields) f.key: TextEditingController(text: asStr(d?[f.key])),
    };
    _icon = asStr(d?['icon_name'], widget.cfg.defaultIcon);
    if (!kContentIcons.containsKey(_icon)) _icon = widget.cfg.defaultIcon;
    _type = asStr(d?['type'], 'email');
    _active = asBool(d?['is_active'], true);
  }

  @override
  void dispose() {
    for (final x in _c.values) {
      x.dispose();
    }
    super.dispose();
  }

  void _usePreset(_Preset p) => setState(() {
    final ka = widget.cfg.presetKeyAr, ke = widget.cfg.presetKeyEn;
    if (ka != null) _c[ka]?.text = p.ar;
    if (ke != null) _c[ke]?.text = p.en;
    if (widget.cfg.icons != null) _icon = p.icon;
  });

  void _submit() {
    if (!(_form.currentState?.validate() ?? false)) return;
    final cfg = widget.cfg;
    // Optional fields are sent as '' (not null) so clearing a field really clears it
    // — the API ignores nulls on PATCH.
    final body = <String, dynamic>{
      for (final f in cfg.fields) f.key: _c[f.key]!.text.trim(),
      if (cfg.icons != null) 'icon_name': _icon,
      if (cfg.contactTypes) ...{'type': _type, 'icon_name': _type},
      if (cfg.hasActive) 'is_active': _active,
    };
    Navigator.pop(context, body);
  }

  Widget _label(String key) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.xs, top: AppSpace.xxs),
    child: Text(key.tr,
        style: AppType.meta(context).copyWith(color: context.colors.textMedium, fontWeight: FontWeight.w600)),
  );

  @override
  Widget build(BuildContext context) {
    context.watch<LangProvider>();
    final cfg = widget.cfg;
    final c = context.colors;
    final ar = AppConfig.lang == 'ar';

    return Column(mainAxisSize: MainAxisSize.min, children: [
      SheetHeader((_isNew ? cfg.newKey : cfg.editKey).tr),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.xxs, AppSpace.lg, AppSpace.lg),
          child: Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (_isNew && cfg.presets.isNotEmpty) ...[
                _label('content_quick_start'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final p in cfg.presets)
                    ActionChip(
                      avatar: cfg.icons == null
                          ? null
                          : Icon(contentIcon(p.icon), size: 16, color: c.primary),
                      label: Text(ar ? p.ar : p.en,
                          style: AppType.meta(context)),
                      backgroundColor: c.inputBg,
                      side: BorderSide(color: c.divider),
                      onPressed: () => _usePreset(p),
                    ),
                ]),
                const SizedBox(height: AppSpace.md),
              ],
              if (cfg.contactTypes) ...[
                _label('content_contact_type'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final e in kContactTypes.entries)
                    ChoiceChip(
                      avatar: Icon(e.value, size: 16, color: _type == e.key ? c.primary : c.textMedium),
                      label: Text('content_type_${e.key}'.tr,
                          style: AppType.meta(context).copyWith(color: _type == e.key ? c.primary : c.textMedium, fontWeight: FontWeight.w600)),
                      selected: _type == e.key,
                      showCheckmark: false,
                      selectedColor: c.primaryWash,
                      backgroundColor: c.inputBg,
                      side: BorderSide(color: _type == e.key ? c.primary : c.divider),
                      onSelected: (_) => setState(() => _type = e.key),
                    ),
                ]),
                const SizedBox(height: AppSpace.md),
              ],
              for (final f in cfg.fields)
                Field(
                  controller: _c[f.key]!,
                  label: f.labelKey.tr,
                  ltr: f.ltr,
                  maxLines: f.lines,
                  validator: f.required
                      ? (v) => (v ?? '').trim().isEmpty ? 'content_required'.tr : null
                      : null,
                ),
              if (cfg.icons != null) ...[
                _label('content_icon'),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final e in cfg.icons!.entries)
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      onTap: () => setState(() => _icon = e.key),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _icon == e.key ? c.primaryFill.withValues(alpha: 0.12) : c.inputBg,
                          borderRadius: BorderRadius.circular(AppRadius.control),
                          border: Border.all(
                              color: _icon == e.key ? c.primaryFill : c.divider,
                              width: _icon == e.key ? 2 : 1),
                        ),
                        child: Icon(e.value,
                            color: _icon == e.key ? c.primary : c.textMedium, size: 24),
                      ),
                    ),
                ]),
                const SizedBox(height: AppSpace.md),
              ],
              if (cfg.hasActive)
                PremiumSwitchRow(
                  icon: Icons.visibility_rounded,
                  title: 'content_visible'.tr,
                  subtitle: 'content_visible_hint'.tr,
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                ),
              const SizedBox(height: AppSpace.xs),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: c.primaryFill,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
                  ),
                  child: Text('save'.tr,
                      style: AppType.section(context).copyWith(color: c.onHero)),
                ),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }
}
