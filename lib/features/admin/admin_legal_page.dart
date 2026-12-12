// lib/features/admin/admin_legal_page.dart
//
// The super admin's Privacy policy and Terms of service (D-308), the "Privacy & terms" tab of the About & terms page
// (admin_content_page.dart).
//
//   AdminLegalPanel        both documents as cards: version · effective date · shipped / customized · sections;
//                          Edit · Preview (the page users read) · Restore default
//   AdminLegalEditorPage   the whole document in Arabic and English: version, effective date, intro, "At a glance"
//                          points, sections (add · move · remove); Save sends it whole
//   LegalDocCard           plain values, pumped by the layout test
//
//   LegalVersionsCard      the versions that were replaced (drawn only when the server keeps them)
//
// Reads : GET    /api/v1/admin/legal/{privacy|terms}   {current, default, customized} (bilingual), and when the server
//                                                      keeps them: draft (or null), history, affected_users
// Writes: PUT    /api/v1/admin/legal/{doc}             the whole document
//         DELETE /api/v1/admin/legal/{doc}             back to the shipped text
//         PUT    /api/v1/admin/legal/{doc}/draft       the same body, kept unpublished (only when `draft` is sent)
// Saving the terms also replaces the older terms sections (the "Terms (older apps)" tab), which installed app
// versions still read. The website's /privacy and /terms pages take the edit at their next build.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/about/about_and_terms_screen.dart' show TermsScreen;

import 'admin_common.dart' as admin show t, asMap;
import 'adm_frame.dart' show AdmLink;
import 'admin_page.dart';
import 'sup/sup_kit.dart';
import 'sup/sup_parts_e.dart';
import 'sup/sup_parts_e_site.dart' show SupBullets;

String _t(String ar, String en) => admin.t(ar, en);

const _base = '/api/v1/admin/legal';
const _docs = ['privacy', 'terms'];

/// A calendar date as midday UTC, so the platform timezone never moves it to the day before.
DateTime _noon(DateTime d) => DateTime.utc(d.year, d.month, d.day, 12);

String _pick(dynamic v) {
  if (v is! Map) return '${v ?? ''}';
  final ar = '${v['ar'] ?? ''}', en = '${v['en'] ?? ''}';
  return _t(ar.isEmpty ? en : ar, en.isEmpty ? ar : en);
}

// ═════════════════════════════════════════════════════════════════════════════
//  The tab: both documents
// ═════════════════════════════════════════════════════════════════════════════

class AdminLegalPanel extends StatefulWidget {
  const AdminLegalPanel({super.key});

  @override
  State<AdminLegalPanel> createState() => _AdminLegalPanelState();
}

class _AdminLegalPanelState extends State<AdminLegalPanel> {
  final _api = ApiClient();
  final _data = <String, Map<String, dynamic>>{};
  Object? _error;
  bool _loading = true;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final got = await Future.wait([for (final d in _docs) _api.get('$_base/$d')]);
      for (var i = 0; i < _docs.length; i++) {
        _data[_docs[i]] = admin.asMap(got[i]);
      }
      _error = null;
    } catch (e) {
      if (_data.isEmpty) {
        _error = e;
      } else {
        appToast(appErrorMessage(e), error: true);
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _edit(String doc) async {
    final d = _data[doc];
    if (d == null) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => AdminLegalEditorPage(
        doc: doc,
        initial: admin.asMap(d['draft'] is Map ? d['draft'] : d['current']),
        published: '${admin.asMap(d['current'])['version'] ?? ''}',
        drafts: d.containsKey('draft'),
        affectedUsers: int.tryParse('${d['affected_users'] ?? ''}'),
      ),
    ));
    if (saved == true) await _load();
  }

  Future<void> _restore(String doc) async {
    final ok = await appConfirm(
      context,
      danger: true,
      confirmLabel: _t('استعادة', 'Restore'),
      message: _t('سيُستبدل النص الحالي بالنص الافتراضي المرفق مع التطبيق. لا يمكن التراجع عن ذلك.',
          'The current text is replaced by the text shipped with the app. This cannot be undone.'),
    );
    if (!ok) return;
    setState(() => _busy = doc);
    try {
      await _api.delete('$_base/$doc');
      appToast(_t('تمت استعادة النص الافتراضي', 'Default text restored'));
      await _load();
    } catch (e) {
      appToast(appErrorMessage(e), error: true);
    }
    if (mounted) setState(() => _busy = null);
  }

  /// Publishes the saved draft as it is.
  Future<void> _publishDraft(String doc) async {
    final d = _data[doc]!;
    final draft = admin.asMap(d['draft']);
    final ok = await showSupConfirm(
      context,
      icon: Icons.publish_rounded,
      title: legalPublishTitle(_pick(draft['title']), '${draft['version'] ?? ''}'),
      message: _legalPublishLine,
      consequences: legalPublishConsequences(
        from: '${admin.asMap(d['current'])['version'] ?? ''}',
        effective: DateTime.tryParse('${draft['effective_date'] ?? ''}'),
        terms: doc == 'terms',
        keepsHistory: d['history'] is List,
        affectedUsers: int.tryParse('${d['affected_users'] ?? ''}'),
      ),
      confirmLabel: legalPublishLabel('${draft['version'] ?? ''}'),
    );
    if (ok == null || !mounted) return;
    setState(() => _busy = doc);
    try {
      await _api.put('$_base/$doc', body: draft);
      appToast(_t('تم النشر', 'Published'));
      await _load();
    } catch (e) {
      appToast(appErrorMessage(e), error: true);
    }
    if (mounted) setState(() => _busy = null);
  }

  void _preview(String doc) => Navigator.of(context).push(MaterialPageRoute(
        settings: RouteSettings(name: doc == 'privacy' ? '/privacy' : '/terms'),
        builder: (_) => TermsScreen(privacy: doc == 'privacy', canAsk: false),
      ));

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppListSkeleton();
    if (_error != null) {
      return AppEmpty(
        icon: Icons.wifi_off_rounded,
        title: _t('تعذر التحميل', 'Could not load'),
        message: appErrorMessage(_error!),
        actionLabel: _t('إعادة المحاولة', 'Retry'),
        onAction: () {
          setState(() => _loading = true);
          _load();
        },
      );
    }
    Widget card(String doc) {
      final cur = admin.asMap(_data[doc]!['current']);
      return LegalDocCard(
        privacy: doc == 'privacy',
        title: _pick(cur['title']),
        version: '${cur['version'] ?? ''}',
        effectiveDate: '${cur['effective_date'] ?? ''}',
        sections: (cur['sections'] as List?)?.length ?? 0,
        points: [for (final h in (cur['highlights'] as List? ?? const [])) _pick(h)].where((x) => x.trim().isNotEmpty).take(3).toList(),
        customized: _data[doc]!['customized'] == true,
        busy: _busy == doc,
        onEdit: () => _edit(doc),
        onPreview: () => _preview(doc),
        onRestore: () => _restore(doc),
      );
    }

    final docs = [for (final doc in _docs) if (_data[doc] != null) doc];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < AppWidth.form.max + AppSpace.xxl || docs.length < 2) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < docs.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.md), card(docs[i])],
          ]);
        }
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: card(docs[0])),
            const SizedBox(width: AppSpace.md),
            Expanded(child: card(docs[1])),
          ]),
        );
      }),
      for (final doc in docs)
        if (_data[doc]!['draft'] case final Map draft) ...[
          const SizedBox(height: AppSpace.md),
          SupNote(
            key: ValueKey('legal_draft_$doc'),
            tone: AppTone.warning,
            icon: Icons.info_outline_rounded,
            lead: _t('في «${_pick(draft['title'])}» تعديل لم يُنشر.', '"${_pick(draft['title'])}" has an unpublished edit.'),
            text: _t('يبقى النص الحالي ظاهرًا للجميع إلى أن تنشره.', 'Everyone keeps reading the current text until you publish it.'),
            action: AppButton.primary(
              label: legalPublishLabel('${draft['version'] ?? ''}'),
              size: AppButtonSize.sm,
              busy: _busy == doc,
              onPressed: _busy == null ? () => _publishDraft(doc) : null,
            ),
          ),
        ],
      const SizedBox(height: AppSpace.md),
      SupNote(
        tone: AppTone.info,
        icon: Icons.public_rounded,
        text: _t(
            'يقرأ الجميع هذين المستندين في التطبيق (حتى قبل تسجيل الدخول) وعلى الموقع alfheemacademy.com/privacy و alfheemacademy.com/terms. يظهر تعديلك في التطبيق فورًا، وعلى الموقع عند بنائه التالي.',
            'Everyone reads these two documents in the app (even before signing in) and on the website at alfheemacademy.com/privacy and alfheemacademy.com/terms. Your edit shows in the app at once, and on the website at its next build.'),
      ),
    ]);
  }
}

/// One document's card (the reference's `.si-doc`). Plain values.
class LegalDocCard extends StatelessWidget {
  const LegalDocCard({
    super.key,
    required this.privacy,
    required this.title,
    required this.version,
    required this.effectiveDate,
    required this.sections,
    required this.customized,
    required this.onEdit,
    required this.onPreview,
    required this.onRestore,
    this.points = const [],
    this.busy = false,
  });

  final bool privacy;
  final String title;
  final String version;
  final String effectiveDate;
  final int sections;
  final bool customized;

  /// The document's "At a glance" points (the first few).
  final List<String> points;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onPreview;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final when = DateTime.tryParse(effectiveDate);
    final meta = [
      if (version.isNotEmpty) '${_t('الإصدار', 'Version')} ${appDigits(version)}',
      if (when != null) '${_t('سارية منذ', 'Effective')} ${AppTime.date(_noon(when))}',
    ].join(_t('، ', ', '));
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SupGlyph(privacy ? Icons.privacy_tip_outlined : Icons.description_outlined, tone: AppTone.gold),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              Text(meta, style: AppType.meta(context)),
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: AppStatusBadge(
              label: customized ? _t('معدّل', 'Customized') : _t('النص الافتراضي', 'Shipped text'),
              tone: customized ? AppTone.warning : AppTone.neutral,
              dense: true,
            ),
          ),
        ]),
        if (points.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          SupBullets(title: _t('باختصار', 'At a glance'), points: points),
        ],
        const SizedBox(height: AppSpace.md),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AppButton.primary(label: _t('تعديل', 'Edit'), icon: Icons.edit_outlined, size: AppButtonSize.sm, onPressed: busy ? null : onEdit),
          AppButton.secondary(label: _t('معاينة', 'Preview'), icon: Icons.visibility_outlined, size: AppButtonSize.sm, onPressed: onPreview),
          if (customized)
            AdmLink(label: _t('استعادة النص الافتراضي', 'Restore default'), onTap: () => busy ? null : onRestore()),
        ]),
      ]),
    );
  }
}

/// "Publish version 4".
String legalPublishLabel(String version) => _t('نشر الإصدار ${appDigits(version)}', 'Publish version $version');

String legalPublishTitle(String name, String version) =>
    _t('تنشر $name، الإصدار ${appDigits(version)}؟', 'Publish $name, version $version?');

String get _legalPublishLine => _t('يقرؤه الجميع في التطبيق فورًا، وعلى الموقع عند بنائه التالي.',
    'Everyone reads it in the app at once, and on the website at its next build.');

/// What publishing a document does, one line each; the people and the history only when the server knows them.
List<SupConseq> legalPublishConsequences({
  required String from,
  required DateTime? effective,
  bool terms = false,
  bool keepsHistory = false,
  int? affectedUsers,
}) =>
    [
      if (affectedUsers != null)
        SupConseq(
            countText(affectedUsers,
                ar1: 'يُطلب من مستخدم واحد الموافقة',
                ar2: 'يُطلب من مستخدمين الموافقة',
                arFew: 'يُطلب من {n} مستخدمين الموافقة',
                arMany: 'يُطلب من {n} مستخدمًا الموافقة',
                en1: '1 user is asked to agree',
                en: '{n} users are asked to agree'),
            tone: AppTone.warning),
      keepsHistory
          ? SupConseq(_t('ينتقل الإصدار ${appDigits(from)} إلى الإصدارات القديمة', 'Version $from moves to the older versions'), tone: AppTone.info)
          : SupConseq(_t('النص الحالي (الإصدار ${appDigits(from)}) يُستبدل بهذا النص', 'The current text (version $from) is replaced by this one'),
              tone: AppTone.warning),
      if (effective != null) SupConseq('${_t('سارية منذ', 'Effective')} ${AppTime.date(_noon(effective))}', tone: AppTone.info),
      if (terms)
        SupConseq(_t('تُستبدل أيضًا أقسام الشروط في الإصدارات القديمة من التطبيق', 'The terms sections older app versions read are replaced too'),
            tone: AppTone.info),
    ];

/// The versions of both documents that newer ones replaced, newest first; a row opens its text. Nothing is drawn while
/// the server keeps no history.
class LegalVersionsCard extends StatefulWidget {
  const LegalVersionsCard({super.key, this.onCount});

  /// How many there are, once known.
  final ValueChanged<int>? onCount;

  @override
  State<LegalVersionsCard> createState() => _LegalVersionsCardState();
}

class _LegalVersionsCardState extends State<LegalVersionsCard> {
  List<Map<String, dynamic>> _items = const [];
  int? _open;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final got = await Future.wait([for (final d in _docs) ApiClient().get('$_base/$d')]);
      final items = [
        for (final d in got)
          for (final h in (admin.asMap(d)['history'] as List? ?? const []))
            if (h is Map) Map<String, dynamic>.from(h),
      ]..sort((a, b) => '${b['until'] ?? ''}'.compareTo('${a['until'] ?? ''}'));
      if (!mounted) return;
      setState(() => _items = items);
      widget.onCount?.call(items.length);
    } catch (_) {
      // the list is a history: the page reads without it
    }
  }

  String _date(dynamic v) {
    final d = DateTime.tryParse('${v ?? ''}');
    return d == null ? '' : AppTime.date(_noon(d));
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: SupBox(
        title: _t('الإصدارات القديمة', 'Older versions'),
        children: [
          for (final (i, h) in _items.indexed) ...[
            InkWell(
              onTap: () => setState(() => _open = _open == i ? null : i),
              child: SupRow(last: i == _items.length - 1 || _open == i, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_t('${_pick(h['title'])}، الإصدار ${appDigits('${h['version'] ?? ''}')}', '${_pick(h['title'])}, version ${h['version'] ?? ''}'),
                        style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                    Text(
                        [
                          if (_date(h['effective_date']).isNotEmpty) '${_t('من', 'From')} ${_date(h['effective_date'])}',
                          if (_date(h['until']).isNotEmpty) '${_t('إلى', 'to')} ${_date(h['until'])}',
                        ].join(' '),
                        style: AppType.meta(context)),
                  ]),
                ),
                Icon(_open == i ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: AppIconSize.md, color: c.textLight),
              ]),
            ),
            if (_open == i)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final s in (h['sections'] as List? ?? const []))
                    if (s is Map) ...[
                      Text(_pick(s['title']), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                      Text(_pick(s['body']), style: AppType.body(context).copyWith(color: c.textMedium)),
                      AppSpace.gapXs,
                    ],
                ]),
              ),
          ],
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  The editor
// ═════════════════════════════════════════════════════════════════════════════

class _Pair {
  _Pair(dynamic v)
      : ar = TextEditingController(text: v is Map ? '${v['ar'] ?? ''}' : ''),
        en = TextEditingController(text: v is Map ? '${v['en'] ?? ''}' : '');

  final TextEditingController ar;
  final TextEditingController en;

  Map<String, String> get value => {'ar': ar.text.trim(), 'en': en.text.trim()};
  bool get isEmpty => ar.text.trim().isEmpty && en.text.trim().isEmpty;

  void dispose() {
    ar.dispose();
    en.dispose();
  }
}

class _Section {
  _Section(Map<String, dynamic> s)
      : id = '${s['id'] ?? ''}',
        icon = '${s['icon'] ?? 'description'}',
        title = _Pair(s['title']),
        body = _Pair(s['body']);

  final String id;
  final String icon;
  final _Pair title;
  final _Pair body;

  void dispose() {
    title.dispose();
    body.dispose();
  }
}

class AdminLegalEditorPage extends StatefulWidget {
  const AdminLegalEditorPage({super.key, required this.doc, required this.initial, this.published, this.drafts = false, this.affectedUsers});

  /// The version everyone reads now, when [initial] is a draft of the next one.
  final String? published;

  /// The server keeps an unpublished edit, so "Save as a draft" is offered.
  final bool drafts;
  final int? affectedUsers;

  final String doc;
  final Map<String, dynamic> initial;

  @override
  State<AdminLegalEditorPage> createState() => _AdminLegalEditorPageState();
}

class _AdminLegalEditorPageState extends State<AdminLegalEditorPage> {
  late final TextEditingController _version;
  late DateTime _effective;
  late final _Pair _title;
  late final _Pair _intro;
  late final List<_Pair> _highlights;
  late final List<_Section> _sections;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    _version = TextEditingController(text: '${d['version'] ?? '1.0'}');
    _effective = DateTime.tryParse('${d['effective_date'] ?? ''}') ?? DateTime.now();
    _title = _Pair(d['title']);
    _intro = _Pair(d['intro']);
    _highlights = [for (final h in (d['highlights'] as List? ?? const [])) _Pair(h)];
    _sections = [for (final s in (d['sections'] as List? ?? const [])) if (s is Map) _Section(Map<String, dynamic>.from(s))];
  }

  @override
  void dispose() {
    _version.dispose();
    _title.dispose();
    _intro.dispose();
    for (final h in _highlights) {
      h.dispose();
    }
    for (final s in _sections) {
      s.dispose();
    }
    super.dispose();
  }

  void _touch() {
    if (!_dirty) setState(() => _dirty = true);
  }

  String get _iso =>
      '${_effective.year.toString().padLeft(4, '0')}-${_effective.month.toString().padLeft(2, '0')}-${_effective.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final got = await showDatePicker(
      context: context,
      initialDate: _effective,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (got != null) {
      setState(() {
        _effective = got;
        _dirty = true;
      });
    }
  }

  Future<void> _save() async {
    if (_sections.isEmpty || _sections.every((s) => s.title.isEmpty)) {
      appToast(_t('أضف قسمًا واحدًا على الأقل', 'Add at least one section'), error: true);
      return;
    }
    final privacy = widget.doc == 'privacy';
    final name = _pick(_title.value).trim().isNotEmpty
        ? _pick(_title.value).trim()
        : (privacy ? _t('سياسة الخصوصية', 'The privacy policy') : _t('شروط الاستخدام', 'The terms of service'));
    final ok = await showSupConfirm(
      context,
      icon: Icons.publish_rounded,
      title: legalPublishTitle(name, _version.text.trim()),
      message: _legalPublishLine,
      consequences: legalPublishConsequences(
        from: widget.published ?? '${widget.initial['version'] ?? ''}',
        effective: _effective,
        terms: !privacy,
        keepsHistory: widget.drafts,
        affectedUsers: widget.affectedUsers,
      ),
      confirmLabel: legalPublishLabel(_version.text.trim()),
    );
    if (ok == null || !mounted) return;
    await _send('$_base/${widget.doc}', _t('تم الحفظ', 'Saved'));
  }

  Future<void> _send(String path, String done) async {
    setState(() => _saving = true);
    try {
      await ApiClient().put(path, body: {
        'version': _version.text.trim(),
        'effective_date': _iso,
        'title': _title.value,
        'intro': _intro.value,
        'highlights': [for (final h in _highlights) if (!h.isEmpty) h.value],
        'sections': [
          for (final s in _sections)
            if (!(s.title.isEmpty && s.body.isEmpty)) {'id': s.id, 'icon': s.icon, 'title': s.title.value, 'body': s.body.value},
        ],
      });
      appToast(done);
      _dirty = false;
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      appToast(appErrorMessage(e), error: true);
    }
    if (mounted) setState(() => _saving = false);
  }

  void _move(int i, int by) {
    final j = i + by;
    if (j < 0 || j >= _sections.length) return;
    setState(() {
      final s = _sections.removeAt(i);
      _sections.insert(j, s);
      _dirty = true;
    });
  }

  Future<void> _remove(int i) async {
    final ok = await appConfirm(context, danger: true, confirmLabel: _t('حذف', 'Delete'), message: _t('حذف هذا القسم؟', 'Delete this section?'));
    if (!ok) return;
    setState(() {
      _sections.removeAt(i).dispose();
      _dirty = true;
    });
  }

  Widget _pair(_Pair p, String label, {int lines = 1}) => LayoutBuilder(builder: (context, box) {
        final ar = AppField(controller: p.ar, label: '$label · ${_t('عربي', 'Arabic')}', maxLines: lines, onChanged: (_) => _touch());
        final en = Directionality(
          textDirection: TextDirection.ltr,
          child: AppField(controller: p.en, label: '$label · ${_t('إنجليزي', 'English')}', maxLines: lines, onChanged: (_) => _touch()),
        );
        if (box.maxWidth < 720) {
          return Column(children: [ar, const SizedBox(height: AppSpace.sm), en]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: ar),
          const SizedBox(width: AppSpace.md),
          Expanded(child: en),
        ]);
      });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final privacy = widget.doc == 'privacy';
    return SupPage(
        kicker: 'a2_legal_kicker'.tr, headline: 'a2_legal_edit_head'.tr,
        title: privacy ? _t('تعديل سياسة الخصوصية', 'Edit the privacy policy') : _t('تعديل شروط الاستخدام', 'Edit the terms of service'),
        dirty: _dirty,
        body: ListView(
        padding: AdminPage.bodyPadding(context),
        children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppSectionTitle(_t('المستند', 'Document')),
              const SizedBox(height: AppSpace.sm),
              Wrap(spacing: AppSpace.md, runSpacing: AppSpace.sm, crossAxisAlignment: WrapCrossAlignment.end, children: [
                SizedBox(
                  width: 180,
                  child: AppField(controller: _version, label: _t('الإصدار', 'Version'), hint: '2.1', onChanged: (_) => _touch()),
                ),
                AppButton.secondary(
                  label: '${_t('سارية منذ', 'Effective')} ${AppTime.date(_noon(_effective))}',
                  icon: Icons.event_rounded,
                  onPressed: _pickDate,
                ),
              ]),
              const SizedBox(height: AppSpace.md),
              _pair(_title, _t('العنوان', 'Title')),
              const SizedBox(height: AppSpace.sm),
              _pair(_intro, _t('المقدمة', 'Introduction'), lines: 4),
            ]),
          ),
          const SizedBox(height: AppSpace.md),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppSectionTitle(_t('باختصار', 'At a glance')),
              Text(_t('نقاط قصيرة تظهر في أعلى الصفحة (حتى 8).', 'Short points shown at the top of the page (up to 8).'),
                  style: AppType.label(context).copyWith(color: c.textMedium, height: 1.5)),
              const SizedBox(height: AppSpace.sm),
              for (var i = 0; i < _highlights.length; i++) ...[
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: _pair(_highlights[i], '${_t('نقطة', 'Point')} ${i + 1}', lines: 2)),
                  IconButton(
                    tooltip: _t('حذف', 'Delete'),
                    icon: Icon(Icons.close_rounded, color: c.textLight),
                    onPressed: () => setState(() {
                      _highlights.removeAt(i).dispose();
                      _dirty = true;
                    }),
                  ),
                ]),
                const SizedBox(height: AppSpace.sm),
              ],
              if (_highlights.length < 8)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton.ghost(
                    label: _t('إضافة نقطة', 'Add a point'),
                    icon: Icons.add_rounded,
                    onPressed: () => setState(() {
                      _highlights.add(_Pair(null));
                      _dirty = true;
                    }),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: AppSpace.md),
          AppBanner(
            icon: Icons.format_list_bulleted_rounded,
            text: _t('في نص القسم: سطر فارغ يبدأ فقرة جديدة، والسطر الذي يبدأ بـ «- » نقطة.',
                'In a section body: a blank line starts a new paragraph, and a line starting with "- " is a bullet.'),
          ),
          const SizedBox(height: AppSpace.md),
          for (var i = 0; i < _sections.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.md),
              child: AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(
                      child: Text('${_t('القسم', 'Section')} ${i + 1}', style: AppType.section(context).copyWith(color: c.textDark)),
                    ),
                    IconButton(
                      tooltip: _t('للأعلى', 'Move up'),
                      icon: const Icon(Icons.arrow_upward_rounded),
                      onPressed: i == 0 ? null : () => _move(i, -1),
                    ),
                    IconButton(
                      tooltip: _t('للأسفل', 'Move down'),
                      icon: const Icon(Icons.arrow_downward_rounded),
                      onPressed: i == _sections.length - 1 ? null : () => _move(i, 1),
                    ),
                    IconButton(
                      tooltip: _t('حذف', 'Delete'),
                      icon: Icon(Icons.delete_outline_rounded, color: c.danger),
                      onPressed: () => _remove(i),
                    ),
                  ]),
                  const SizedBox(height: AppSpace.xs),
                  _pair(_sections[i].title, _t('العنوان', 'Title')),
                  const SizedBox(height: AppSpace.sm),
                  _pair(_sections[i].body, _t('النص', 'Text'), lines: 8),
                ]),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.secondary(
              label: _t('إضافة قسم', 'Add a section'),
              icon: Icons.add_rounded,
              onPressed: () => setState(() {
                _sections.add(_Section(const {'icon': 'description'}));
                _dirty = true;
              }),
            ),
          ),
        ],
      ),
        actions: [
          if (widget.drafts)
            AppButton.secondary(
              label: _t('حفظ كمسودة', 'Save as a draft'),
              onPressed: _saving || !_dirty ? null : () => _send('$_base/${widget.doc}/draft', _t('حُفظت المسودة', 'Draft saved')),
            ),
          AppButton.primary(label: _t('حفظ', 'Save'), icon: Icons.check_rounded, busy: _saving, onPressed: _saving ? null : _save),
        ],
      );
  }
}
