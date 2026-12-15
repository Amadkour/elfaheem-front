// lib/features/admin/content/content_form_page.dart — adds or edits one row of a content bank (reminders, Quran notes,
// grammar rules and lessons; an exercise has NahwExerciseEditor). The fields are data (contentFields); the server's
// answer to a wrong one stands under that field. A reminder shows its ayat or hadith as the server resolves the
// reference, read-only: sacred text is never typed. Pops the saved [ContentRow].
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/admin/v4/editors/ed_kit.dart';
import 'package:flutter_education_app/features/hubs/admin_content.dart';
import 'package:flutter_education_app/features/hubs/hubs_json.dart';

import '../adm_kit.dart';
import '../sup/sup_kit.dart';
import 'content_parts.dart';
import 'content_words.dart';

class ContentFormPage extends StatefulWidget {
  const ContentFormPage({super.key, required this.bank, required this.lookups, this.row, this.api});

  final ContentBank bank;
  final ContentLookups lookups;

  /// Null: a new row.
  final ContentRow? row;
  final AdminContentApi? api;

  @override
  State<ContentFormPage> createState() => _ContentFormPageState();
}

bool _same(Object? a, Object? b) {
  Object? plain(Object? v) => v == '' || v is List && v.isEmpty ? null : v;
  return jsonEncode(plain(a)) == jsonEncode(plain(b));
}

class _ContentFormPageState extends State<ContentFormPage> {
  static const _refs = ['kind', 'surah', 'ayah_from', 'ayah_to', 'collection', 'number'];

  late final AdminContentApi _api = widget.api ?? AdminContentApi();
  late final List<ContentField> _fields = contentFields(widget.bank);

  /// What the form holds, in the server's names; a reminder's reference is read out of its resolved text.
  late final Map<String, dynamic> _start = _initial();
  late final Map<String, dynamic> _v = {..._start};
  final Map<String, String> _errors = {};
  String? _error;
  bool _busy = false, _saved = false;

  ContentRow? _preview;
  String? _previewError;
  bool _checking = false;
  Timer? _timer;
  int _seq = 0;

  bool get _isNew => widget.row == null;

  Map<String, dynamic> _initial() {
    final r = widget.row;
    if (r == null) return {for (final f in _fields) if (f.initial != null) f.key: f.initial};
    final ayah = r.ayah, hadith = r.hadith;
    return {
      for (final f in _fields) f.key: r.raw[f.key],
      if (ayah != null) ...{'surah': ayah.surah, 'ayah_from': ayah.from, 'ayah_to': ayah.to},
      if (hadith != null) ...{'collection': hadith.collection, 'number': hadith.number},
    };
  }

  @override
  void initState() {
    super.initState();
    if (widget.row?.ayah != null || widget.row?.hadith != null) _preview = widget.row;
    // the lists may have failed before the page opened
    widget.lookups.load(widget.bank).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<ContentField> get _shown => [for (final f in _fields) if (f.isShown(_v)) f];

  bool get _dirty => !_saved && _shown.any((f) => !_same(_v[f.key], _start[f.key]));

  void _set(String key, Object? value) {
    setState(() {
      _v[key] = value;
      _errors.remove(key);
      _error = null;
      if (key == 'scope') {
        _v['ref_no'] = null;
        if (value == 'page') {
          _v['ayah_from'] = null;
          _v['ayah_to'] = null;
        }
      }
      if (key == 'kind') {
        if (value == 'hadith') _v['collection'] ??= 'bukhari';
        if (contentNeedsReader(widget.bank, _v) && _v['status'] == 'approved') _v['status'] = 'pending_review';
      }
    });
    if (widget.bank == ContentBank.reminders && _refs.contains(key)) _recheck();
  }

  // ── the resolved text of a reminder ──

  Map<String, dynamic> _reference() => {
        for (final f in _shown)
          if (_refs.contains(f.key) && _clean(_v[f.key]) != null) f.key: _clean(_v[f.key]),
      };

  void _recheck() {
    _timer?.cancel();
    final seq = ++_seq;
    final ref = _reference();
    setState(() {
      _previewError = null;
      _preview = null;
      _checking = false;
    });
    final ready = ref['kind'] == 'ayah' ? ref['surah'] != null && ref['ayah_from'] != null : ref['number'] != null;
    if (!ready) return;
    if (!_isNew && _refs.every((k) => _same(_v[k], _start[k]))) {
      setState(() => _preview = widget.row);
      return;
    }
    _timer = Timer(const Duration(milliseconds: 500), () async {
      setState(() => _checking = true);
      try {
        final p = await _api.check(widget.bank, {...ref, 'status': 'draft'});
        if (mounted && seq == _seq) setState(() => _preview = p);
      } catch (e) {
        if (mounted && seq == _seq) setState(() => _previewError = contentErrorText(e));
      } finally {
        if (mounted && seq == _seq) setState(() => _checking = false);
      }
    });
  }

  // ── saving ──

  Object? _clean(Object? v) => v is String ? (v.trim().isEmpty ? null : v.trim()) : v;

  Map<String, dynamic> _body() {
    if (_isNew) return {for (final f in _shown) if (_clean(_v[f.key]) != null) f.key: _clean(_v[f.key])};
    final changed = {
      for (final f in _shown) if (!f.onceOnly && !_same(_v[f.key], _start[f.key])) f.key: _clean(_v[f.key]),
      // a page note has no ayat: the ones of the surah note it was are emptied
      if (_v['scope'] == 'page' && _start['ayah_from'] != null) ...{'ayah_from': null, 'ayah_to': null},
    };
    // a reference is sent whole: one of its parts alone could not be checked
    if (widget.bank == ContentBank.reminders && changed.keys.any(_refs.contains)) changed.addAll(_reference());
    return changed;
  }

  bool _check() {
    final e = <String, String>{};
    for (final f in _shown) {
      final v = _clean(_v[f.key]);
      if (v == null) {
        if (f.required) e[f.key] = contentWhyText('empty');
      } else if (f.input == ContentInput.number && v is int && (v < (f.min ?? v) || v > (f.max ?? v))) {
        e[f.key] = contentWhyText('out_of_range', {'min': f.min, 'max': f.max});
      }
    }
    if ((_v['status'] ?? 'draft') != 'draft' && _fields.any((f) => f.key == 'source_ref') && _clean(_v['source_ref']) == null) {
      e['source_ref'] = 'cm_source_needed'.tr;
    }
    setState(() {
      _errors
        ..clear()
        ..addAll(e);
      _error = e.isEmpty ? null : 'cm_fix_fields'.tr;
    });
    return e.isEmpty;
  }

  Future<void> _save() async {
    if (!_check()) return;
    setState(() => _busy = true);
    try {
      final body = _body();
      final r = _isNew ? await _api.create(widget.bank, body) : await _api.update(widget.bank, widget.row!.id!, body);
      if (!mounted) return;
      setState(() => _saved = true);
      showAppNotice((r.status == 'pending_review' ? 'cm_saved_waiting' : 'cm_saved').tr);
      Navigator.of(context).pop(r);
    } catch (e) {
      if (!mounted) return;
      final x = ApiException.from(e);
      final d = apiErrorDetail(x);
      final field = x.code == 'content_bad_value' ? hubStr(d['field']).split(RegExp(r'[.\[]')).first : '';
      setState(() {
        _busy = false;
        if (_shown.any((f) => f.key == field)) {
          _errors[field] = contentWhyText(hubStr(d['why']), d);
          _error = 'cm_fix_fields'.tr;
        } else {
          _error = field.isEmpty ? contentErrorText(e) : '${contentFieldName(field)}: ${contentErrorText(e)}';
        }
      });
    }
  }

  // ── the fields ──

  Widget _field(ContentField f) {
    final id = ValueKey('content.form.${f.key}.${f.input.name}');
    final err = _errors[f.key];
    final label = f.required || f.initial != null ? f.label : '${f.label} (${'cm_optional'.tr})';
    final Widget w;
    switch (f.input) {
      case ContentInput.text || ContentInput.lines:
        return _TextInput(
          key: id,
          field: f,
          label: label,
          value: hubStr(_v[f.key]),
          error: err,
          enabled: !f.onceOnly || _isNew,
          onChanged: (v) => _set(f.key, v),
        );
      case ContentInput.number:
        w = AppNumberField(
          key: id,
          label: label,
          initialValue: hubIntN(_v[f.key]),
          min: f.min,
          max: f.max,
          helper: f.helper,
          onChanged: (v) => _set(f.key, v?.toInt()),
        );
      case ContentInput.pick:
        var options = widget.lookups.options(f);
        if (f.key == 'status') {
          options = {
            // a review sets this one; it stays listed only while the row has it
            if (_start['status'] == 'rejected') 'rejected': contentStatusName('rejected'),
            for (final e in options.entries)
              if (e.key != 'approved' || !contentNeedsReader(widget.bank, _v) || _start['status'] == 'approved') e.key: e.value,
          };
        }
        final v = _v[f.key];
        if (f.lookup != null && options.isEmpty) {
          // the list could not be read: the value itself
          w = f.lookup == 'rule_key'
              ? _TextInput(key: id, field: f, label: label, value: hubStr(v), onChanged: (x) => _set(f.key, x))
              : AppNumberField(key: id, label: label, initialValue: hubIntN(v), min: 1, onChanged: (x) => _set(f.key, x?.toInt()));
        } else {
          w = AppPicker<Object>(
            key: id,
            label: label,
            value: options.containsKey(v) ? v : null,
            options: options,
            allowNone: !f.required,
            noneLabel: f.key == 'band' ? 'cm_band_all'.tr : null,
            hint: v == null ? 'cm_choose'.tr : '$v',
            onChanged: (x) => _set(f.key, x),
          );
        }
      case ContentInput.toggle:
        w = AppSwitchTile(key: id, title: f.label, subtitle: f.helper, value: _v[f.key] != false, onChanged: (v) => _set(f.key, v));
      case ContentInput.examples:
        w = _ExamplesInput(
          value: hubMaps(_v[f.key]),
          surahs: widget.lookups.options(const ContentField('surah', ContentInput.pick, lookup: 'surah')),
          onChanged: (v) => _set(f.key, v),
        );
      case ContentInput.mistakes:
        w = _MistakesInput(value: hubMaps(_v[f.key]), onChanged: (v) => _set(f.key, v));
    }
    final help = f.input == ContentInput.pick ? f.helper : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      w,
      if (help != null) Padding(padding: const EdgeInsets.only(top: AppSpace.xxs), child: Text(help, style: AppType.meta(context))),
      if (err != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Semantics(liveRegion: true, child: Text(err, style: AppType.meta(context).copyWith(color: context.colors.danger))),
        ),
    ]);
  }

  /// Short fields stand side by side when there is room.
  Widget _form(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const gap = AppSpace.md;
        final two = box.maxWidth >= AppWidth.strip;
        final half = ((box.maxWidth - gap) / 2).floorToDouble();
        bool short(ContentField f) =>
            f.input == ContentInput.pick || f.input == ContentInput.number || const ['title_ar', 'title_en', 'number', 'key'].contains(f.key);
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final f in _shown) SizedBox(width: two && short(f) ? half : box.maxWidth, child: _field(f)),
        ]);
      });

  Widget _resolved(BuildContext context) {
    final p = _preview, err = _previewError;
    if (p != null) return ContentSacredText(row: p);
    if (_checking) return const AppListSkeleton(items: 1, withAvatar: false, padding: EdgeInsets.zero);
    if (err != null) return AdmNoticeBanner(icon: Icons.error_outline_rounded, text: err, tone: context.colors.kit.error);
    return Text('cm_preview_wait'.tr, style: AppType.meta(context));
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bank;
    final title = '${_isNew ? 'cm_new' : 'cm_edit'}_${b.name}'.tr;
    return AdmPage(
      pageKey: const ValueKey(kContentManagerFeature),
      title: title,
      kicker: contentBankName(b),
      headline: title,
      subtitle: 'cm_form_${b.name}'.tr,
      width: AppWidth.reading,
      dirty: _dirty && !_busy,
      refreshable: false,
      ride: true,
      body: ListView(padding: SupPage.bodyPadding(context), children: [
        AdmListCard(children: [
          if (contentNeedsReader(b, _v)) ContentReaderBanner(bank: b, live: _start['status'] == 'approved'),
          _form(context),
          if (b == ContentBank.reminders) ...[
            AdmSecHeading(title: 'cm_preview'.tr),
            _resolved(context),
          ],
          if (_error != null) Semantics(liveRegion: true, child: Text(_error!, style: AppType.body(context).copyWith(color: context.colors.danger))),
          Row(children: [
            Expanded(child: AppButton.secondary(label: 'cm_cancel'.tr, expand: true, onPressed: _busy ? null : () => Navigator.of(context).maybePop())),
            AppSpace.gapSm,
            Expanded(
              child: AppButton.primary(
                key: const ValueKey('content.form.save'),
                label: 'cm_save'.tr,
                expand: true,
                busy: _busy,
                onPressed: _busy || !_isNew && !_dirty ? null : _save,
              ),
            ),
          ]),
        ]),
      ]),
    );
  }
}

/// A text field that owns its controller and shows the server's complaint.
class _TextInput extends StatefulWidget {
  const _TextInput({super.key, required this.field, required this.label, required this.value, required this.onChanged, this.error, this.enabled = true});

  final ContentField field;
  final String label, value;
  final String? error;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<_TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<_TextInput> {
  late final _c = TextEditingController(text: widget.value);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.field;
    final lines = f.input == ContentInput.lines;
    return AppField(
      controller: _c,
      label: widget.label,
      required: f.required,
      maxLength: f.max,
      maxLines: !lines ? 1 : ((f.max ?? 0) > 1000 ? 8 : 3),
      keyboard: lines ? TextInputType.multiline : null,
      ltr: f.ltr,
      helper: f.helper,
      errorText: widget.error,
      enabled: widget.enabled,
      onChanged: widget.onChanged,
    );
  }
}

/// A list of small maps edited in place: the rows, removing one, adding one.
mixin _Rows<W extends StatefulWidget> on State<W> {
  late List<Map<String, dynamic>> rows;

  /// Bumped when a row goes, so the rows after it rebuild with their own text.
  int shape = 0;
  void tell(List<Map<String, dynamic>> rows);

  void put(int i, String k, Object? v) {
    rows = [for (var j = 0; j < rows.length; j++) j == i ? {...rows[j], k: v} : rows[j]];
    tell(rows);
  }

  void add(Map<String, dynamic> row) => _reshape([...rows, row]);
  void drop(int i) => _reshape([...rows]..removeAt(i));

  void _reshape(List<Map<String, dynamic>> next) {
    setState(() {
      rows = next;
      shape++;
    });
    tell(next);
  }
}

/// A lesson's examples: typed ones, and ones that point at a word of the Quran by its place.
class _ExamplesInput extends StatefulWidget {
  const _ExamplesInput({required this.value, required this.surahs, required this.onChanged});

  final List<Map<String, dynamic>> value;
  final Map<Object, String> surahs;
  final ValueChanged<List<Map<String, dynamic>>> onChanged;

  @override
  State<_ExamplesInput> createState() => _ExamplesInputState();
}

class _ExamplesInputState extends State<_ExamplesInput> with _Rows<_ExamplesInput> {
  @override
  void initState() {
    super.initState();
    rows = [...widget.value];
  }

  @override
  void tell(List<Map<String, dynamic>> rows) => widget.onChanged(rows);

  List<Widget> _quran(int i, Map<String, dynamic> r) => [
        Text('cm_ex_quran_d'.tr, style: AppType.meta(context)),
        if (widget.surahs.isEmpty)
          AppNumberField(label: 'cm_f_surah'.tr, initialValue: hubIntN(r['surah']), min: 1, max: 114, onChanged: (v) => put(i, 'surah', v?.toInt()))
        else
          AppPicker<Object>(
            label: 'cm_f_surah'.tr,
            value: hubIntN(r['surah']),
            options: widget.surahs,
            hint: 'cm_choose'.tr,
            onChanged: (v) => setState(() => put(i, 'surah', v)),
          ),
        AppNumberField(label: 'cm_f_ayah'.tr, initialValue: hubIntN(r['ayah']), min: 1, max: 286, onChanged: (v) => put(i, 'ayah', v?.toInt())),
        // the server counts from 0, people from 1
        AppNumberField(
          label: 'cm_f_word_index'.tr,
          initialValue: r['word_index'] == null ? null : hubInt(r['word_index']) + 1,
          min: 1,
          max: 200,
          onChanged: (v) => put(i, 'word_index', v == null ? null : v.toInt() - 1),
        ),
        EdText(label: 'cm_f_role'.tr, value: hubStr(r['role']), onChanged: (v) => put(i, 'role', v)),
        EdText(label: 'cm_f_source_ref'.tr, value: hubStr(r['source_ref']), onChanged: (v) => put(i, 'source_ref', v)),
      ];

  List<Widget> _typed(int i, Map<String, dynamic> r) => [
        EdText(label: 'cm_f_example'.tr, value: hubStr(r['text']), maxLines: 2, onChanged: (v) => put(i, 'text', v)),
        EdText(label: 'cm_f_example_note'.tr, value: hubStr(r['note']), maxLines: 2, onChanged: (v) => put(i, 'note', v)),
      ];

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppFieldLabel('cm_f_examples'.tr),
        for (final (i, r) in rows.indexed)
          EdRow(
            key: ValueKey('content.example.$shape.$i'),
            onRemove: () => drop(i),
            child: _Spaced(r.containsKey('surah') ? _quran(i, r) : _typed(i, r)),
          ),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.tonal(label: 'cm_ex_add'.tr, icon: Icons.add_rounded, size: AppButtonSize.sm, onPressed: () => add({'text': '', 'note': ''})),
          AppButton.tonal(
            label: 'cm_ex_add_quran'.tr,
            icon: Icons.menu_book_rounded,
            size: AppButtonSize.sm,
            onPressed: () => add({'surah': null, 'ayah': null, 'word_index': 0, 'role': '', 'source_ref': ''}),
          ),
        ]),
      ]);
}

class _Spaced extends StatelessWidget {
  const _Spaced(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final (i, w) in children.indexed) ...[if (i > 0) AppSpace.gapSm, w],
      ]);
}

/// The common mistakes of a lesson: what is said, what is right, and why.
class _MistakesInput extends StatefulWidget {
  const _MistakesInput({required this.value, required this.onChanged});

  final List<Map<String, dynamic>> value;
  final ValueChanged<List<Map<String, dynamic>>> onChanged;

  @override
  State<_MistakesInput> createState() => _MistakesInputState();
}

class _MistakesInputState extends State<_MistakesInput> with _Rows<_MistakesInput> {
  @override
  void initState() {
    super.initState();
    rows = [...widget.value];
  }

  @override
  void tell(List<Map<String, dynamic>> rows) => widget.onChanged(rows);

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppFieldLabel('cm_f_mistakes'.tr),
        for (final (i, r) in rows.indexed)
          EdRow(
            key: ValueKey('content.mistake.$shape.$i'),
            onRemove: () => drop(i),
            child: _Spaced([
              for (final k in const ['wrong', 'right', 'why'])
                EdText(label: 'cm_f_$k'.tr, value: hubStr(r[k]), maxLines: k == 'why' ? 2 : 1, onChanged: (v) => put(i, k, v)),
            ]),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.tonal(
            label: 'cm_mistake_add'.tr,
            icon: Icons.add_rounded,
            size: AppButtonSize.sm,
            onPressed: () => add({'wrong': '', 'right': '', 'why': ''}),
          ),
        ),
      ]);
}
