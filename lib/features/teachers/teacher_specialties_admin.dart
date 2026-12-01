// lib/features/teachers/teacher_specialties_admin.dart — SUPER ADMIN: the teaching specialties (V5 T5; back T1,
// migration 0198): what a teacher may apply for, the badge each verified one shows, and the documents each asks for.
//
//   GET  /api/v1/admin/teachers/specialties            every specialty, switched off ones too
//   POST /api/v1/admin/teachers/specialties            {key, name_ar, name_en, badge_ar, badge_en, enabled, sort}
//                                                      (400 bad_key · bad_value, 409 key_exists)
//   PUT  /api/v1/admin/teachers/specialties/{key}      the same fields; the key never changes (404 not_found)
//   GET  /api/v1/teachers/specialties                  the documents each enabled specialty asks for (the counts)
//
// The documents themselves (which specialties, accepted kinds, size limit) are edited on the required documents
// page (admin_required_documents_page.dart), opened from this page's hero.
//
//   TeacherSpecialtiesPage  the page
//   TeacherSpecialtiesView  the list from plain values (the layout test draws it)
//   TeacherSpecialtyForm    add / edit, in a sheet
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart' as plural;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/adm_kit.dart' show admRole;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/admin/admin_required_documents_page.dart' show AdminRequiredDocumentsPage;
import 'package:flutter_education_app/features/admin/sup/sup_kit.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';

/// The key rule (the server's: `packages.subject` is 10 characters).
final RegExp kSpecialtyKeyRe = RegExp(r'^[a-z][a-z0-9_]{1,9}$');

String documentsCountText(int n) => plural.countText(n,
    ar0: 'لا مستندات مطلوبة', en0: 'No documents asked', ar1: 'مستند واحد', ar2: 'مستندان', arFew: '{n} مستندات', arMany: '{n} مستنداً', en1: '1 document', en: '{n} documents');

class TeacherSpecialtiesPage extends StatefulWidget {
  const TeacherSpecialtiesPage({super.key, this.api});

  final TeachersApi? api;

  @override
  State<TeacherSpecialtiesPage> createState() => _TeacherSpecialtiesPageState();
}

class _TeacherSpecialtiesPageState extends State<TeacherSpecialtiesPage> {
  late final TeachersApi _api = widget.api ?? TeachersApi();
  List<TeacherSpecialty>? _items;
  Map<String, List<TeacherDocType>> _docs = const {};
  String? _error, _busy;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rows = await _api.adminSpecialties();
      Map<String, List<TeacherDocType>> docs = const {};
      try {
        docs = {for (final s in await _api.specialties()) s.key: s.documents};
      } catch (_) {
        // the counts are a help; the list stands without them
      }
      if (!mounted) return;
      setState(() {
        _items = rows;
        _docs = docs;
      });
    } catch (e) {
      if (mounted) setState(() => _error = teachersErrorText(e));
    }
  }

  Future<void> _edit([TeacherSpecialty? s]) async {
    final out = await showAppSheet<TeacherSpecialty>(
      context,
      (ctx) => AppSheetContent(
        title: s == null ? t('تخصص جديد', 'New specialty') : s.name,
        icon: Icons.category_outlined,
        children: [TeacherSpecialtyForm(initial: s, nextSort: (_items ?? const []).length)],
      ),
    );
    if (out == null || !mounted) return;
    await _save(out, created: s == null);
  }

  Future<void> _save(TeacherSpecialty s, {bool created = false}) async {
    setState(() => _busy = s.key);
    try {
      if (created) {
        await _api.createSpecialty(s);
      } else {
        await _api.updateSpecialty(s);
      }
      if (!mounted) return;
      showAppNotice(t('حُفظ التخصص', 'The specialty is saved'));
      setState(() => _busy = null);
      await _load();
    } catch (e) {
      if (mounted) setState(() => _busy = null);
      showAppNotice(teachersErrorText(e), error: true);
    }
  }

  void _toggle(TeacherSpecialty s, bool on) => unawaited(_save(TeacherSpecialty(
        key: s.key,
        nameAr: s.nameAr,
        nameEn: s.nameEn,
        badgeAr: s.badgeAr,
        badgeEn: s.badgeEn,
        enabled: on,
        sort: s.sort,
      )));

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final on = items?.where((s) => s.enabled).length;
    return SupPage(
      role: admRole(context),
      title: t('التخصصات والمستندات', 'Specialties and documents'),
      kicker: t('مراجعة المعلمين', 'Teacher review'),
      headline: t('ما يتقدّم له المعلم، وشارة كل تخصص موثّق', 'What a teacher applies for, and each verified specialty\'s badge'),
      line: t('لكل تخصص اسم وشارة، ومستنداته تُضبط في صفحة المستندات المطلوبة.',
          'Each specialty has a name and a badge; its documents are set on the required documents page.'),
      width: AppWidth.content,
      onRefresh: _load,
      helpPageId: 'admin.teacher_documents',
      stats: [if (on != null) AppHeroStat(value: '$on', label: t('تخصص مفعّل', 'Specialties on'))],
      actions: [
        AppButton.primary(
          key: const ValueKey('specialties.add'),
          label: t('أضف تخصصاً', 'Add a specialty'),
          icon: Icons.add_rounded,
          onPressed: items == null ? null : () => _edit(),
        ),
        SupHeroButton(
          key: const ValueKey('specialties.documents'),
          label: t('المستندات المطلوبة', 'Required documents'),
          icon: Icons.folder_shared_rounded,
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(
              settings: const RouteSettings(name: '/admin/required-documents'),
              builder: (_) => const AdminRequiredDocumentsPage(),
            ));
            if (mounted) unawaited(_load());
          },
        ),
      ],
      body: ListView(padding: SupPage.bodyPadding(context), children: [
        if (_error != null)
          AppErrorState(message: _error, onRetry: _load)
        else if (items == null)
          const AppListSkeleton(items: 4, padding: EdgeInsets.zero)
        else
          TeacherSpecialtiesView(items: items, documents: _docs, busyKey: _busy, onEdit: _edit, onToggle: _toggle),
      ]),
    );
  }
}

/// The specialties as cards: names, the badge as students see it, how many documents it asks for, on / off, Edit.
class TeacherSpecialtiesView extends StatelessWidget {
  const TeacherSpecialtiesView({super.key, required this.items, this.documents = const {}, this.busyKey, this.onEdit, this.onToggle});

  final List<TeacherSpecialty> items;

  /// key → the documents the specialty asks for (an enabled one; a switched-off specialty has none listed).
  final Map<String, List<TeacherDocType>> documents;
  final String? busyKey;
  final ValueChanged<TeacherSpecialty>? onEdit;
  final void Function(TeacherSpecialty s, bool on)? onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (items.isEmpty) {
      return AppEmpty(icon: Icons.category_outlined, title: t('لا تخصصات بعد', 'No specialties yet'), message: t('أضف أول تخصص من الأعلى.', 'Add the first specialty from the top.'));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final s in items) ...[
        AppCard(
          key: ValueKey('specialty.${s.key}'),
          onTap: onEdit == null ? null : () => onEdit!(s),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(teacherSubjectIcon(s.key), color: s.enabled ? c.primary : c.textMedium, size: AppIconSize.lg),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(s.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(
                    [s.key, t(s.nameEn, s.nameAr), if (s.enabled && documents[s.key] != null) documentsCountText(documents[s.key]!.length)]
                        .where((x) => x.trim().isNotEmpty)
                        .join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context).copyWith(color: c.textMedium),
                  ),
                ]),
              ),
              const SizedBox(width: AppSpace.xs),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
                child: Center(
                  child: AppSwitch(
                    key: ValueKey('specialty.on.${s.key}'),
                    value: s.enabled,
                    semanticLabel: '${t('مفعّل', 'On')}: ${s.name}',
                    onChanged: onToggle == null || busyKey != null ? null : (v) => onToggle!(s, v),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: AppSpace.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppStatusBadge(label: s.badge, tone: s.enabled ? AppTone.success : AppTone.neutral, icon: Icons.verified_rounded, dense: true),
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.sm),
      ],
    ]);
  }
}

/// Add / edit one specialty; pops the edited [TeacherSpecialty] (the key is fixed once created).
class TeacherSpecialtyForm extends StatefulWidget {
  const TeacherSpecialtyForm({super.key, this.initial, this.nextSort = 0});

  final TeacherSpecialty? initial;
  final int nextSort;

  @override
  State<TeacherSpecialtyForm> createState() => _TeacherSpecialtyFormState();
}

class _TeacherSpecialtyFormState extends State<TeacherSpecialtyForm> {
  late final _key = TextEditingController(text: widget.initial?.key ?? '');
  late final _nameAr = TextEditingController(text: widget.initial?.nameAr ?? '');
  late final _nameEn = TextEditingController(text: widget.initial?.nameEn ?? '');
  late final _badgeAr = TextEditingController(text: widget.initial?.badgeAr ?? '');
  late final _badgeEn = TextEditingController(text: widget.initial?.badgeEn ?? '');
  late bool _enabled = widget.initial?.enabled ?? true;
  late int _sort = widget.initial?.sort ?? widget.nextSort;
  String? _keyError, _nameError;

  bool get _isNew => widget.initial == null;

  @override
  void dispose() {
    for (final c in [_key, _nameAr, _nameEn, _badgeAr, _badgeEn]) {
      c.dispose();
    }
    super.dispose();
  }

  TeacherSpecialty get _value => TeacherSpecialty(
        key: _key.text.trim().toLowerCase(),
        nameAr: _nameAr.text.trim(),
        nameEn: _nameEn.text.trim(),
        badgeAr: _badgeAr.text.trim(),
        badgeEn: _badgeEn.text.trim(),
        enabled: _enabled,
        sort: _sort,
      );

  void _send() {
    final v = _value;
    setState(() {
      _keyError = _isNew && !kSpecialtyKeyRe.hasMatch(v.key)
          ? t('من 2 إلى 10: حروف إنجليزية صغيرة وأرقام و _ ، تبدأ بحرف', '2 to 10 lowercase letters, digits or _, starting with a letter')
          : null;
      _nameError = v.nameAr.isEmpty || v.nameEn.isEmpty ? t('الاسم مطلوب بالعربية والإنجليزية', 'A name is needed in Arabic and English') : null;
    });
    if (_keyError != null || _nameError != null) return;
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppField(
        key: const ValueKey('specialty.key'),
        controller: _key,
        label: t('المفتاح (لا يتغير بعد الحفظ)', 'Key (fixed once saved)'),
        hint: 'quran',
        ltr: true,
        enabled: _isNew,
        maxLength: 10,
        required: true,
        errorText: _keyError,
      ),
      AppField(key: const ValueKey('specialty.name_ar'), controller: _nameAr, label: t('الاسم بالعربية', 'Name in Arabic'), required: true, maxLength: 120, errorText: _nameError),
      AppField(key: const ValueKey('specialty.name_en'), controller: _nameEn, label: t('الاسم بالإنجليزية', 'Name in English'), required: true, maxLength: 120, ltr: true),
      AppField(
        key: const ValueKey('specialty.badge_ar'),
        controller: _badgeAr,
        label: t('الشارة بالعربية (اختياري)', 'Badge in Arabic (optional)'),
        hint: 'معلم قرآن موثّق',
        maxLength: 120,
        onChanged: (_) => setState(() {}),
      ),
      AppField(
        key: const ValueKey('specialty.badge_en'),
        controller: _badgeEn,
        label: t('الشارة بالإنجليزية (اختياري)', 'Badge in English (optional)'),
        hint: 'Verified Quran Teacher',
        maxLength: 120,
        ltr: true,
        onChanged: (_) => setState(() {}),
      ),
      Text(t('كما تظهر للطلاب:', 'As students see it:'), style: AppType.meta(context).copyWith(color: c.textMedium)),
      const SizedBox(height: AppSpace.xxs),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppStatusBadge(label: _value.badge, tone: AppTone.success, icon: Icons.verified_rounded, dense: true),
      ),
      const SizedBox(height: AppSpace.sm),
      AppNumberField(
        key: const ValueKey('specialty.sort'),
        initialValue: _sort,
        label: t('الترتيب', 'Order'),
        min: 0,
        max: 999,
        onChanged: (v) => _sort = (v ?? 0).toInt(),
      ),
      AppSwitchTile(
        icon: Icons.check_circle_rounded,
        title: t('مفعّل', 'On'),
        subtitle: t('يظهر للمعلمين عند التقديم. إيقافه لا يُسقطه من بطاقة تحمله.', 'Teachers can pick it when applying. Switching it off never drops it from a card that has it.'),
        value: _enabled,
        onChanged: (v) => setState(() => _enabled = v),
      ),
      const SizedBox(height: AppSpace.sm),
      AppButton.primary(key: const ValueKey('specialty.save'), label: t('احفظ', 'Save'), expand: true, onPressed: _send),
      const SizedBox(height: AppSpace.md),
    ]);
  }
}
