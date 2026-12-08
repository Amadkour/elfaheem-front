// features/admin/admin_required_documents_page.dart
// Admin: documents teachers must upload at registration (additional_register_screen).
//
// The admin can add any document a teacher must submit (title in Arabic +
// English, description, icon, required / optional, active), reorder them
// (move up / down), flip "required" / "active" with one tap, edit and delete.
// V5 (T5): each document also names the teacher specialties it is asked of
// (`specialty_keys`, none = every specialty), the file kinds it takes
// (`accept`: pdf | jpg | png | webp, none = all four) and its size limit
// (`max_mb` 1 – 10, empty = 10). The specialty list is GET /teachers/specialties.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdText;
import 'package:provider/provider.dart';

import 'admin_common.dart';
import 'adm_kit.dart' show admRole;
import 'sup/sup_kit.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show TeachersApi;
import 'package:flutter_education_app/features/teachers/teachers_models.dart'
    show TeacherSpecialty, kTeacherDocKinds, kTeacherDocPlatformMaxMb, teacherDocKindsLabel, teacherSubjectLabel;

/// icon_name (stored in the DB) → icon. Use the same map in
/// additional_register_screen so the teacher sees the icon the admin picked.
const Map<String, IconData> kDocIcons = {
  'description': Icons.description_rounded,
  'badge': Icons.badge_rounded,
  'school': Icons.school_rounded,
  'assignment': Icons.assignment_rounded,
  'workspace_premium': Icons.workspace_premium_rounded,
  'credit_card': Icons.credit_card_rounded,
  'verified_user': Icons.verified_user_rounded,
  'folder': Icons.folder_rounded,
  'article': Icons.article_rounded,
  'history_edu': Icons.history_edu_rounded,
  'contact_page': Icons.contact_page_rounded,
  'work': Icons.work_rounded,
  'photo_camera': Icons.photo_camera_rounded,
  'language': Icons.language_rounded,
};

IconData docIcon(String? name) => kDocIcons[name] ?? Icons.description_rounded;

/// One-tap starting points when adding a document (stored in both languages,
/// so these are data, not translation keys).
const _presets = [
  _Preset('الهوية الشخصية', 'National ID', 'badge'),
  _Preset('المؤهل الدراسي', 'University degree', 'school'),
  _Preset('السيرة الذاتية', 'CV / Resume', 'contact_page'),
  _Preset('شهادة خبرة', 'Experience certificate', 'work'),
  _Preset('رخصة مزاولة التدريس', 'Teaching license', 'workspace_premium'),
  _Preset('صورة شخصية', 'Personal photo', 'photo_camera'),
];

class _Preset {
  const _Preset(this.ar, this.en, this.icon);

  final String ar, en, icon;
}

class AdminRequiredDocumentsPage extends StatefulWidget {
  const AdminRequiredDocumentsPage({super.key});

  @override
  State<AdminRequiredDocumentsPage> createState() => _AdminRequiredDocumentsPageState();
}

class _AdminRequiredDocumentsPageState extends State<AdminRequiredDocumentsPage> {
  static const _base = '/api/v1/admin/required-documents';
  final _api = ApiClient();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  Object? _error;
  DateTime? _loadedAt;
  final Set<Object> _busyIds = {};
  // V5: the specialties a document can be asked of (the form's chips; empty when they cannot be read)
  List<TeacherSpecialty> _specialties = const [];

  @override
  void initState() {
    super.initState();
    _load();
    _loadSpecialties();
  }

  Future<void> _loadSpecialties() async {
    try {
      final r = await TeachersApi().specialties();
      if (mounted) setState(() => _specialties = r);
    } catch (_) {
      // the form then offers no specialty choice: a new document is asked of every specialty
    }
  }

  /// "Quran, Fiqh · PDF · up to 5 MB" under a document's title.
  String _rules(Map<String, dynamic> d) {
    final keys = [for (final k in (d['specialty_keys'] is List ? d['specialty_keys'] as List : const [])) '$k'];
    final accept = [for (final k in (d['accept'] is List ? d['accept'] as List : const [])) '$k'];
    final mb = asInt(d['max_mb']);
    return [
      keys.isEmpty ? t('كل التخصصات', 'Every specialty') : keys.map(teacherSubjectLabel).join(t('، ', ', ')),
      teacherDocKindsLabel(accept),
      t('حتى ${mb <= 0 ? kTeacherDocPlatformMaxMb : mb} ميجابايت', 'up to ${mb <= 0 ? kTeacherDocPlatformMaxMb : mb} MB'),
    ].join(' · ');
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final r = await _api.get(_base);
      _items = asMapList(r);
      _error = null;
      _loadedAt = DateTime.now();
    } catch (e) {
      // a failed refresh keeps the rows on screen
      if (_items.isEmpty || !silent) {
        if (_items.isEmpty) _error = e;
      }
      if (_items.isNotEmpty) showAppNotice(appErrorMessage(e), error: true);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _move(int from, int to) async {
    if (to < 0 || to >= _items.length) return;
    final it = _items.removeAt(from);
    _items.insert(to, it);
    setState(() {});
    try {
      await _api.post('$_base/reorder', body: {'ids': _items.map((e) => e['id']).toList()});
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
      _load(silent: true);
    }
  }

  Future<void> _toggle(Map<String, dynamic> d, String key) async {
    final id = d['id'] as Object;
    if (_busyIds.contains(id)) return;
    final v = !asBool(d[key]);
    setState(() => _busyIds.add(id));
    try {
      await _api.put('$_base/${d['id']}', body: {key: v});
      if (mounted) {
        // replace the row with a copy: the response map is never mutated in place
        final i = _items.indexWhere((e) => e['id'] == id);
        if (i >= 0) _items[i] = {..._items[i], key: v};
      }
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
    }
    if (mounted) setState(() => _busyIds.remove(id));
  }

  Future<void> _delete(Map<String, dynamic> d) async {
    final ok = await appConfirm(
      context,
      message: '${_title(d)}\n${'doc_delete_confirm'.tr}',
      confirmLabel: 'delete'.tr,
      danger: true,
    );
    if (!ok) return;
    try {
      final r = await _api.delete('$_base/${d['id']}');
      showAppNotice(r is Map && r['disabled'] == true ? 'doc_disabled_instead'.tr : 'doc_deleted'.tr);
      await _load(silent: true);
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
    }
  }

  Future<void> _edit([Map<String, dynamic>? d]) async {
    final body = await showAppSheet<Map<String, dynamic>>(context, (ctx) => _DocForm(doc: d, specialties: _specialties));
    if (body == null) return;
    try {
      if (d == null) {
        await _api.post(_base, body: body);
      } else {
        await _api.put('$_base/${d['id']}', body: body);
      }
      showAppNotice('doc_saved'.tr);
      await _load(silent: true);
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
    }
  }

  // ── helpers ──────────────────────────────────────────────────────────────
  bool get _ar => AppConfig.lang == 'ar';

  String _title(Map<String, dynamic> d) {
    final ar = asStr(d['title_ar']);
    final en = asStr(d['title_en']);
    return _ar ? ar : (en.isEmpty ? ar : en);
  }

  String _otherTitle(Map<String, dynamic> d) {
    final ar = asStr(d['title_ar']);
    final en = asStr(d['title_en']);
    return _ar ? en : ar;
  }

  /// A switch with a 48 px hit area (the track alone is 28 px high).
  Widget _toggleCell(Map<String, dynamic> d, String key, String label) => Semantics(
        label: label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
          child: Center(
            child: AppSwitch(
              value: asBool(d[key]),
              semanticLabel: label,
              onChanged: _busyIds.contains(d['id']) ? null : (_) => _toggle(d, key),
            ),
          ),
        ),
      );

  /// One document of the list (the reference's `.rd-row`): move up / down, the icon box, the title with its two
  /// states and how many uploaded it, the rules line; the two switches and Edit / Delete at the end.
  Widget _row(Map<String, dynamic> d, int i, {required bool wide}) {
    final c = context.colors;
    final tone = c.kit.accent(AppAccent.sky);
    final required = asBool(d['is_required']), active = asBool(d['is_active']);
    final other = _otherTitle(d);
    final arrows = Column(mainAxisSize: MainAxisSize.min, children: [
      AppIconButton(
        key: ValueKey('doc.up.${d['id']}'),
        icon: Icons.keyboard_arrow_up_rounded,
        tooltip: t('تحريك لأعلى', 'Move up'),
        onPressed: i > 0 ? () => _move(i, i - 1) : null,
      ),
      AppIconButton(
        key: ValueKey('doc.down.${d['id']}'),
        icon: Icons.keyboard_arrow_down_rounded,
        tooltip: t('تحريك لأسفل', 'Move down'),
        onPressed: i < _items.length - 1 ? () => _move(i, i + 1) : null,
      ),
    ]);
    final switches = Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (final (key, label) in [('is_required', 'doc_required'.tr), ('is_active', 'doc_active'.tr)])
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: AppType.meta(context)),
          _toggleCell(d, key, label),
        ]),
    ]);
    final buttons = Row(mainAxisSize: MainAxisSize.min, children: [
      AppIconButton(icon: Icons.edit_outlined, tooltip: t('تعديل', 'Edit'), onPressed: () => _edit(d)),
      AppIconButton(icon: Icons.delete_outline_rounded, tooltip: 'delete'.tr, onPressed: () => _delete(d)),
    ]);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(_title(d), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
      if (other.isNotEmpty) Text(other, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      const SizedBox(height: AppSpace.xxs),
      Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        AppStatusBadge(
            label: required ? 'a2g_doc_required'.tr : 'a2g_doc_optional'.tr,
            tone: required ? AppTone.success : AppTone.neutral,
            dense: true),
        AppStatusBadge(
            label: active ? 'a2g_doc_on'.tr : 'a2g_doc_off'.tr,
            tone: active ? AppTone.info : AppTone.neutral,
            dense: true),
        Text(mdText('a2g_doc_uploads', {'n': '${asInt(d['uploads'])}'}), style: AppType.meta(context)),
      ]),
      Text(_rules(d), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
    ]);
    return InkWell(
      key: ValueKey('doc.row.${d['id']}'),
      borderRadius: BorderRadius.circular(AppRadius.tile),
      onTap: () => _edit(d),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xxs, AppSpace.xs, AppSpace.sm, AppSpace.xs),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.kit.line, width: AppBorder.hairline),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            arrows,
            AppSpace.gapXs,
            Container(
              width: AppIconSize.xl,
              height: AppIconSize.xl,
              decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
              child: Icon(docIcon(d['icon_name'] as String?), size: AppIconSize.sm, color: tone.ink),
            ),
            AppSpace.gapSm,
            Expanded(child: text),
            if (wide) ...[AppSpace.gapSm, switches],
            buttons,
          ]),
          if (!wide) Padding(padding: const EdgeInsetsDirectional.only(start: AppTouch.min), child: switches),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LangProvider>(); // whole page re-translates when the language changes
    final requiredActive = _items.where((e) => asBool(e['is_required']) && asBool(e['is_active'])).length;
    final active = _items.where((e) => asBool(e['is_active'])).length;
    final uploads = _items.fold<int>(0, (s, e) => s + asInt(e['uploads']));
    final ready = !_loading && _error == null;
    final Widget list;
    if (_loading) {
      list = const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    } else if (_error != null) {
      list = AppErrorState(message: appErrorMessage(_error), onRetry: _load);
    } else if (_items.isEmpty) {
      list = AppEmpty(icon: Icons.note_add_rounded, title: 'doc_empty'.tr);
    } else {
      list = LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= AppWidth.strip * 1.3;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < _items.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpace.xs),
              _row(_items[i], i, wide: wide),
            ],
          ]);
        },
      );
    }
    // redesign A2 (AdmTeachers, required documents): the role's hero with how many documents and how many of them are
    // required, the four figures, then the list in one card in the order the teacher sees it
    return SupPage(
      role: admRole(context),
      title: 'required_documents_title'.tr,
      kicker: 'required_documents_title'.tr,
      helpPageId: 'admin.teacher_documents',
      headline: ready
          ? mdText('a2g_docs_head', {
              'n': countText(_items.length,
                  ar0: 'لا توجد مستندات', ar1: 'مستند واحد', ar2: 'مستندان', arFew: '{n} مستندات', arMany: '{n} مستندًا',
                  en0: 'No documents', en1: 'One document', en: '{n} documents'),
              'm': '$requiredActive',
            })
          : 'required_documents_title'.tr,
      line: 'a2g_docs_line'.tr,
      width: AppWidth.content,
      updatedAt: _loadedAt,
      onRefresh: _loading ? null : () => _load(silent: true),
      // ONE "add" button: the hero's (the empty state only explains)
      actions: [
        AppButton.hot(
          label: 'doc_add'.tr,
          icon: Icons.add_rounded,
          onPressed: _loading || _error != null ? null : () => _edit(),
        ),
      ],
      stats: [
        if (ready) ...[
          AppHeroStat(value: '${_items.length}', label: 'a2g_docs_stat_all'.tr),
          AppHeroStat(value: '$requiredActive', label: 'a2g_doc_required'.tr),
          AppHeroStat(value: '$active', label: 'a2g_doc_on'.tr),
          AppHeroStat(value: '$uploads', label: 'a2g_docs_stat_uploads'.tr),
        ],
      ],
      body: ListView(padding: SupPage.bodyPadding(context), children: [
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('a2g_docs_card'.tr, style: AppType.section(context)),
            const SizedBox(height: AppSpace.xxs),
            Text('doc_intro'.tr, style: AppType.meta(context)),
            const SizedBox(height: AppSpace.sm),
            list,
          ]),
        ),
      ]),
    );
  }
}

// ── add / edit form (bottom sheet) ───────────────────────────────────────────
/// Owns its controllers, so they are disposed only after the sheet's closing
/// animation (no "used after being disposed" errors).
class _DocForm extends StatefulWidget {
  const _DocForm({this.doc, this.specialties = const []});

  final Map<String, dynamic>? doc;
  final List<TeacherSpecialty> specialties;

  @override
  State<_DocForm> createState() => _DocFormState();
}

class _DocFormState extends State<_DocForm> {
  late final TextEditingController _titleAr;
  late final TextEditingController _titleEn;
  late final TextEditingController _descAr;
  late final TextEditingController _descEn;
  late String _icon;
  late bool _required;
  late bool _active;
  bool _tried = false;
  // V5: none = every specialty / every kind; max_mb null = the platform's 10
  late Set<String> _specialtyKeys;
  late Set<String> _accept;
  int? _maxMb;

  bool get _isNew => widget.doc == null;

  @override
  void initState() {
    super.initState();
    final d = widget.doc;
    _titleAr = TextEditingController(text: asStr(d?['title_ar']));
    _titleEn = TextEditingController(text: asStr(d?['title_en']));
    _descAr = TextEditingController(text: asStr(d?['description_ar']));
    _descEn = TextEditingController(text: asStr(d?['description_en']));
    _icon = asStr(d?['icon_name'], 'description');
    _required = d?['is_required'] ?? true;
    _active = d?['is_active'] ?? true;
    _specialtyKeys = {for (final k in (d?['specialty_keys'] is List ? d!['specialty_keys'] as List : const [])) '$k'};
    _accept = {for (final k in (d?['accept'] is List ? d!['accept'] as List : const [])) '$k'};
    final mb = asInt(d?['max_mb']);
    _maxMb = mb >= 1 && mb <= kTeacherDocPlatformMaxMb ? mb : null;
  }

  @override
  void dispose() {
    _titleAr.dispose();
    _titleEn.dispose();
    _descAr.dispose();
    _descEn.dispose();
    super.dispose();
  }

  void _usePreset(_Preset p) => setState(() {
        _titleAr.text = p.ar;
        _titleEn.text = p.en;
        _icon = p.icon;
      });

  void _submit() {
    if (_titleAr.text.trim().isEmpty) {
      setState(() => _tried = true);
      return;
    }
    String? n(TextEditingController t) => t.text.trim().isEmpty ? null : t.text.trim();
    Navigator.pop(context, <String, dynamic>{
      'title_ar': _titleAr.text.trim(),
      'title_en': n(_titleEn),
      'description_ar': n(_descAr),
      'description_en': n(_descEn),
      'icon_name': _icon.isEmpty ? 'description' : _icon,
      'is_required': _required,
      'is_active': _active,
      // the whole set each time (PUT changes only what is sent; an empty list = every specialty / every kind)
      'specialty_keys': [for (final s in widget.specialties) if (_specialtyKeys.contains(s.key)) s.key, ..._specialtyKeys.where((k) => !widget.specialties.any((s) => s.key == k))],
      'accept': [for (final k in kTeacherDocKinds) if (_accept.contains(k)) k],
      'max_mb': _maxMb,
    });
  }

  Widget _label(String key) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xs, top: AppSpace.xxs),
        child: Text(key.tr, style: AppType.label(context)),
      );

  @override
  Widget build(BuildContext context) {
    context.watch<LangProvider>();
    final c = context.colors;
    final ar = AppConfig.lang == 'ar';

    return AppSheetContent(
      title: _isNew ? 'doc_new'.tr : 'doc_edit'.tr,
      children: [
        if (_isNew) ...[
          _label('doc_quick_add'),
          Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            children: [
              for (final p in _presets) AppChoiceChip(label: ar ? p.ar : p.en, icon: docIcon(p.icon), selected: false, onTap: () => _usePreset(p)),
            ],
          ),
          AppSpace.gapMd,
        ],
        AppField(controller: _titleAr, label: 'doc_title_ar'.tr, onChanged: (_) => setState(() {})),
        if (_tried && _titleAr.text.trim().isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: Text('doc_title_required'.tr, style: AppType.meta(context).copyWith(color: c.danger)),
          ),
        AppField(controller: _titleEn, label: 'doc_title_en'.tr, ltr: true),
        AppField(controller: _descAr, label: 'doc_desc_ar'.tr, maxLines: 2),
        AppField(controller: _descEn, label: 'doc_desc_en'.tr, maxLines: 2, ltr: true),
        _label('doc_icon'),
        Wrap(
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xs,
          children: [
            for (final e in kDocIcons.entries)
              InkWell(
                borderRadius: AppRadius.cardAll,
                onTap: () => setState(() => _icon = e.key),
                child: AnimatedContainer(
                  duration: AppMotion.of(context).fast,
                  width: AppTouch.min,
                  height: AppTouch.min,
                  decoration: BoxDecoration(
                    color: _icon == e.key ? c.primaryFill.withValues(alpha: 0.12) : c.inputBg,
                    borderRadius: AppRadius.cardAll,
                    border: Border.all(
                      color: _icon == e.key ? c.primaryFill : c.divider,
                      width: _icon == e.key ? AppBorder.focus : AppBorder.hairline,
                    ),
                  ),
                  child: Icon(e.value, color: _icon == e.key ? c.primary : c.textMedium, size: AppIconSize.lg),
                ),
              ),
          ],
        ),
        AppSpace.gapMd,
        // V5: which specialties ask for it, the kinds it takes and its size limit
        if (widget.specialties.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs, top: AppSpace.xxs),
            child: Text(t('يُطلب من تخصص', 'Asked of the specialty'), style: AppType.label(context)),
          ),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppChoiceChip(
              key: const ValueKey('doc.specialty.all'),
              label: t('كل التخصصات', 'Every specialty'),
              selected: _specialtyKeys.isEmpty,
              onTap: () => setState(_specialtyKeys.clear),
            ),
            for (final sp in widget.specialties)
              AppChoiceChip(
                key: ValueKey('doc.specialty.${sp.key}'),
                label: sp.name,
                selected: _specialtyKeys.contains(sp.key),
                onTap: () => setState(() => _specialtyKeys.contains(sp.key) ? _specialtyKeys.remove(sp.key) : _specialtyKeys.add(sp.key)),
              ),
          ]),
          AppSpace.gapMd,
        ],
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs, top: AppSpace.xxs),
          child: Text(t('أنواع الملفات المقبولة', 'Accepted file kinds'), style: AppType.label(context)),
        ),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppChoiceChip(
            key: const ValueKey('doc.accept.all'),
            label: t('الكل', 'All'),
            selected: _accept.isEmpty,
            onTap: () => setState(_accept.clear),
          ),
          for (final k in kTeacherDocKinds)
            AppChoiceChip(
              key: ValueKey('doc.accept.$k'),
              label: k.toUpperCase(),
              selected: _accept.contains(k),
              onTap: () => setState(() => _accept.contains(k) ? _accept.remove(k) : _accept.add(k)),
            ),
        ]),
        AppSpace.gapMd,
        AppNumberField(
          key: const ValueKey('doc.max_mb'),
          initialValue: _maxMb,
          label: t('أقصى حجم بالميجابايت (1 – 10)', 'Largest size in MB (1 – 10)'),
          hint: '$kTeacherDocPlatformMaxMb',
          min: 1,
          max: kTeacherDocPlatformMaxMb,
          onChanged: (v) => _maxMb = v?.toInt().clamp(1, kTeacherDocPlatformMaxMb),
        ),
        AppSpace.gapMd,
        AppSwitchTile(
          icon: Icons.priority_high_rounded,
          title: 'doc_required'.tr,
          subtitle: 'doc_required_hint'.tr,
          value: _required,
          onChanged: (v) => setState(() => _required = v),
        ),
        AppSwitchTile(
          icon: Icons.check_circle_rounded,
          title: 'doc_active'.tr,
          subtitle: 'doc_active_hint'.tr,
          value: _active,
          onChanged: (v) => setState(() => _active = v),
        ),
        AppSpace.gapXs,
        AppButton.primary(label: 'save'.tr, expand: true, onPressed: _submit),
      ],
    );
  }
}
