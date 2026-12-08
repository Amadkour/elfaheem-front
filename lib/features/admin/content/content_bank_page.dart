// lib/features/admin/content/content_bank_page.dart — one page for the content manager's banks (design AdmContent
// 039-042): the reminders, the Quran notes, and the grammar bank (rules, lessons and exercises as tabs of one page).
// The list is BankFrame (shared with the games bank); a row opens beside it (a page on a phone) with its whole text, its
// second-reader state, and edit / remove / its own change history.
//
//   ContentBankPage.reminders() · .quranNotes() · .nahw()
//   ContentRowPane    the opened row over plain values
//
// Calls: hubs/admin_content.dart. Kill switch `admin.content_manager` (the grammar bank also `admin.nahw`). Without
// `learning.manage` nothing can be changed here; the server refuses too.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/admin/v4/editors/ed_kit.dart' show EdSelect;
import 'package:flutter_education_app/features/hubs/admin_content.dart';
import 'package:flutter_education_app/features/hubs/hubs_json.dart';
import 'package:flutter_education_app/features/nahw/admin/nahw_admin_api.dart' show kNahwAdminKey, nahwAdminOff;
import 'package:flutter_education_app/features/nahw/admin/nahw_admin_page.dart' show NahwAdminPage, NahwExerciseEditor;
import 'package:flutter_education_app/features/nahw/admin/nahw_exercise_draft.dart';
import 'package:flutter_education_app/features/nahw/nahw_exercise_view.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText;

import '../adm_kit.dart';
import '../sup/sup_kit.dart';
import '../sup/sup_parts_d.dart' show SupConsequence, showSupConfirm;
import '../sup/sup_parts_k.dart' show showSupReason;
import 'bank_frame.dart';
import 'content_form_page.dart';
import 'content_history_page.dart';
import 'content_import_page.dart';
import 'content_parts.dart';
import 'content_words.dart';

class ContentBankPage extends StatefulWidget {
  const ContentBankPage({super.key, required this.banks, this.api, this.lookups});
  const ContentBankPage.reminders({super.key, this.api, this.lookups}) : banks = const [ContentBank.reminders];
  const ContentBankPage.quranNotes({super.key, this.api, this.lookups}) : banks = const [ContentBank.quranNotes];
  const ContentBankPage.nahw({super.key, this.api, this.lookups})
      : banks = const [ContentBank.nahwRules, ContentBank.nahwLessons, ContentBank.nahwExercises];

  final List<ContentBank> banks;
  final AdminContentApi? api;
  final ContentLookups? lookups;

  @override
  State<ContentBankPage> createState() => _ContentBankPageState();
}

/// What one tab holds.
class _Tab {
  List<ContentRow> rows = const [];
  int total = 0, gen = 0;
  bool loading = true, moreBusy = false, hasMore = false, loaded = false;
  String? error;
  String q = '';
  Map<String, Object> filters = {};

  /// The open row; null: the first one until it is [closed].
  int? open;
  bool closed = false;
}

class _ContentBankPageState extends State<ContentBankPage> {
  late final AdminContentApi _api = widget.api ?? AdminContentApi();
  late final ContentLookups _names = widget.lookups ?? ContentLookups(api: _api);
  late final List<_Tab> _tabs = [for (final _ in widget.banks) _Tab()];
  int _at = 0;

  /// Waiting for a second reader (reviewed banks; null until read).
  int? _waiting;

  ContentBank get _bank => widget.banks[_at];
  _Tab get _t => _tabs[_at];
  bool get _nahw => widget.banks.length > 1;

  @override
  void initState() {
    super.initState();
    _enter();
  }

  void _enter() {
    if (!_t.loaded) _load();
    _names.load(_bank).then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _load({bool more = false}) async {
    final t = _t, b = _bank;
    final gen = ++t.gen;
    setState(() {
      t.loading = !more;
      t.moreBusy = more;
      t.error = null;
    });
    if (!more && b.reviewed) unawaited(_countWaiting(b));
    try {
      final p = await _api.list(b, q: t.q.isEmpty ? null : t.q, filters: t.filters, skip: more ? t.rows.length : 0);
      if (!mounted || gen != t.gen) return;
      setState(() {
        t
          ..rows = more ? [...t.rows, ...p.items] : p.items
          ..total = p.total
          ..hasMore = p.hasMore
          ..loaded = true;
      });
    } catch (e) {
      if (!mounted || gen != t.gen) return;
      setState(() => t.error = contentErrorText(e));
      if (t.rows.isNotEmpty) showAppNotice(t.error!, error: true);
    } finally {
      if (mounted && gen == t.gen) {
        setState(() {
          t.loading = false;
          t.moreBusy = false;
        });
      }
    }
  }

  Future<void> _countWaiting(ContentBank b) async {
    try {
      final p = await _api.list(b, filters: const {'status': 'pending_review'}, limit: 1);
      if (mounted) setState(() => _waiting = p.total);
    } catch (_) {}
  }

  void _filter(String key, Object? v) {
    setState(() {
      _t.filters = {..._t.filters, key: ?v}..removeWhere((k, _) => k == key && v == null);
      _t.rows = const [];
      _t.open = null;
    });
    _load();
  }

  void _search(String v) {
    if (v.trim() == _t.q) return;
    setState(() {
      _t.q = v.trim();
      _t.open = null;
    });
    _load();
  }

  void _clear() {
    setState(() {
      _t
        ..q = ''
        ..filters = {}
        ..rows = const []
        ..open = null;
    });
    _load();
  }

  /// The saved row in the list at once, then the list as the server sees it.
  void _changed(ContentRow? row, {int? removed}) {
    setState(() {
      _t.rows = [
        for (final r in _t.rows)
          if (r.id != removed) r.id == row?.id ? row! : r,
      ];
      if (row != null) {
        _t
          ..open = row.id
          ..closed = false;
      }
    });
    _load();
  }

  // ── what can be done ──

  Future<ContentRow?> _edit(BuildContext context, [ContentRow? row]) async {
    final b = _bank;
    final ContentRow? saved;
    if (b == ContentBank.nahwExercises) {
      saved = await _editExercise(context, row);
    } else {
      saved = await Navigator.of(context).push<ContentRow>(MaterialPageRoute(
        builder: (_) => ContentFormPage(bank: b, row: row, api: _api, lookups: _names),
      ));
    }
    if (saved != null && mounted) _changed(saved);
    return saved;
  }

  /// A new exercise belongs to a lesson: that is chosen first.
  Future<ContentRow?> _editExercise(BuildContext context, ContentRow? row) async {
    int? lesson;
    if (row == null) {
      final List<ContentRow> lessons;
      try {
        lessons = (await _api.list(ContentBank.nahwLessons, limit: 200)).items;
      } catch (e) {
        showAppNotice(contentErrorText(e), error: true);
        return null;
      }
      if (!context.mounted) return null;
      lesson = await showAppSheet<int>(context, (ctx) => ContentLessonSheet(lessons: lessons));
      if (lesson == null || !context.mounted) return null;
    }
    ContentRow? saved;
    await showAppSheet<void>(
      context,
      (_) => NahwExerciseEditor(
        draft: row == null ? NahwExerciseDraft() : NahwExerciseDraft.from(row.raw),
        onSave: (body) async {
          try {
            saved = row == null
                ? await _api.create(ContentBank.nahwExercises, {...body, 'lesson_id': lesson})
                : await _api.update(ContentBank.nahwExercises, row.id!, body);
            showAppNotice('cm_saved'.tr);
            return null;
          } catch (e) {
            return contentErrorText(e);
          }
        },
      ),
    );
    return saved;
  }

  Future<bool> _remove(BuildContext context, ContentRow row) async {
    final b = _bank;
    final exercise = b == ContentBank.nahwExercises;
    final ok = await showSupConfirm(
      context,
      title: (exercise ? 'cm_off_title' : 'cm_remove_title').tr,
      message: contentRowTitle(b, row),
      confirmLabel: (exercise ? 'cm_off' : 'cm_remove').tr,
      icon: exercise ? Icons.visibility_off_outlined : Icons.delete_outline_rounded,
      danger: true,
      consequences: [
        SupConsequence('cm_remove_c1'.tr, warn: true),
        SupConsequence('cm_remove_c2'.tr),
      ],
    );
    if (!ok) return false;
    try {
      await _api.remove(b, row.id!);
      showAppNotice((exercise ? 'cm_off_done' : 'cm_removed').tr);
      if (mounted) _changed(null, removed: exercise ? null : row.id);
      return true;
    } catch (e) {
      showAppNotice(contentErrorText(e), error: true);
      return false;
    }
  }

  Future<ContentRow?> _review(BuildContext context, ContentRow row, bool approve) async {
    String? note;
    if (approve) {
      final ok = await showSupConfirm(
        context,
        title: 'cm_approve_title'.tr,
        message: contentRowTitle(_bank, row),
        confirmLabel: 'cm_approve'.tr,
        icon: Icons.verified_outlined,
        consequences: [SupConsequence('cm_approve_c1'.tr, warn: true), SupConsequence('cm_approve_c2'.tr)],
      );
      if (!ok) return null;
    } else {
      note = await showSupReason(context, title: 'cm_reject_title'.tr, line: 'cm_reject_line'.tr, confirmLabel: 'cm_reject'.tr, hint: 'cm_reject_hint'.tr, framed: true);
      if (note == null || note.trim().isEmpty) return null;
    }
    try {
      final r = await _api.review(_bank, row.id!, approve: approve, note: note?.trim());
      showAppNotice((approve ? 'cm_approved' : 'cm_rejected').tr);
      if (mounted) _changed(r);
      return r;
    } catch (e) {
      showAppNotice(contentErrorText(e), error: true);
      return null;
    }
  }

  void _history(BuildContext context, [ContentRow? row]) => Navigator.of(context)
      .push(MaterialPageRoute<void>(
        builder: (_) => ContentHistoryPage(table: contentTable(_bank), rowId: row == null ? null : '${row.id}', api: _api),
      ))
      .then((_) {
        if (mounted) _load();
      });

  Future<void> _import() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ContentImportPage(bank: _bank, api: _api, lookups: _names)));
    if (mounted) _load();
  }

  // ── the row beside the list, or on its own page ──

  Widget _pane(BuildContext context, ContentRow r, {VoidCallback? onClose, ValueChanged<ContentRow>? onRow, VoidCallback? onGone}) {
    final can = contentCanEdit();
    return ContentRowPane(
      bank: _bank,
      row: r,
      names: _names,
      onClose: onClose,
      onHistory: () => _history(context, r),
      onEdit: !can || _bank == ContentBank.nahwExercises && !kNahwEditableKinds.contains(r.kind)
          ? null
          : () async {
              final s = await _edit(context, r);
              if (s != null) onRow?.call(s);
            },
      onRemove: !can || _bank == ContentBank.nahwExercises && !r.active
          ? null
          : () async {
              if (await _remove(context, r)) onGone?.call();
            },
      onReview: !can
          ? null
          : (approve) async {
              final s = await _review(context, r, approve);
              if (s != null) onRow?.call(s);
            },
    );
  }

  void _open(ContentRow r, bool split) {
    if (split) {
      setState(() => _t
        ..open = r.id
        ..closed = false);
      return;
    }
    var now = r;
    admPushPane<void>(
      context,
      title: contentBankName(_bank),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => _pane(
          ctx,
          now,
          onRow: (x) {
            if (ctx.mounted) set(() => now = x);
          },
          onGone: () {
            if (ctx.mounted) Navigator.of(ctx).maybePop();
          },
        ),
      ),
    );
  }

  Widget _list(bool split, ContentRow? open) {
    final t = _t, b = _bank;
    return BankFrame(
      key: ValueKey('content.bank.${b.name}'),
      tabs: !_nahw
          ? null
          : AppTabs(
              key: const ValueKey('content.tabs'),
              items: [for (final x in widget.banks) AppTabItem('cm_t_${x.name}'.tr, count: x == b && t.loaded ? t.total : null)],
              index: _at,
              expand: true,
              onChanged: (i) {
                setState(() => _at = i);
                _enter();
              },
            ),
      bar: !_nahw || !contentCanEdit() || nahwAdminOff()
          ? null
          : Align(
              alignment: AlignmentDirectional.centerStart,
              child: AdmLink(
                label: 'cm_levels'.tr,
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NahwAdminPage())).then((_) {
                  if (mounted) _load();
                }),
              ),
            ),
      searchHint: 'cm_s_${b.name}'.tr,
      onSearch: _search,
      searched: t.q.isNotEmpty,
      active: t.filters.length,
      onClear: _clear,
      filters: [
        for (final f in contentFilters(b))
          if (_names.options(f) case final o when o.isNotEmpty)
            EdSelect<Object>(
              key: ValueKey('content.filter.${b.name}.${f.key}'),
              label: f.label,
              value: t.filters[f.key] ?? '',
              options: [('', 'cm_all'.tr), for (final e in o.entries) (e.key, e.value)],
              onChanged: (v) => _filter(f.key, v == '' ? null : v),
            ),
      ],
      loading: t.loading,
      moreBusy: t.moreBusy,
      hasMore: t.hasMore,
      onMore: () => _load(more: true),
      error: t.error,
      onRetry: _load,
      emptyIcon: contentBankIcon(b),
      emptyTitle: 'cm_e_${b.name}'.tr,
      emptyText: contentCanEdit() ? 'cm_empty_d'.tr : null,
      rows: [
        for (final r in t.rows)
          ContentRowTile(
            key: ValueKey('content.row.${b.name}.${r.id}'),
            bank: b,
            row: r,
            names: _names,
            selected: split && r.id == open?.id,
            onTap: () => _open(r, split),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _t, b = _bank;
    final can = contentCanEdit();
    final open = t.closed ? null : t.rows.where((r) => r.id == t.open).firstOrNull ?? t.rows.firstOrNull;
    final page = _nahw ? 'nahw' : b.name;
    final waiting = _waiting;
    return AdmPage(
      pageKey: ValueKey(_nahw && AppConfig.disableList.contains(kNahwAdminKey) ? kNahwAdminKey : kContentManagerFeature),
      title: 'cm_p_$page'.tr,
      kicker: 'cm_p_$page'.tr,
      headline: 'cm_ph_$page'.tr,
      subtitle: 'cm_pl_$page'.tr,
      helpPageId: _nahw ? 'admin.nahw_bank' : (b == ContentBank.reminders ? 'admin.reminders' : 'admin.quran_notes'),
      width: AppWidth.full,
      ride: true,
      onRefresh: _load,
      stats: [
        if (b.reviewed) AppHeroStat(value: t.loaded ? appNumber(t.total) : '—', label: 'cm_stat_shown'.tr),
        if (b.reviewed && waiting != null)
          AppHeroStat(value: appNumber(waiting), label: 'cm_stat_waiting'.tr, onTap: () => _filter('status', 'pending_review')),
      ],
      actions: [
        SupHeroButton(label: 'cm_history'.tr, icon: Icons.history_rounded, onTap: () => _history(context)),
        if (can) SupHeroButton(key: const ValueKey('content.import'), label: 'cm_import'.tr, icon: Icons.upload_file_rounded, onTap: _import),
      ],
      primaryAction: can
          ? SupHeroButton(key: const ValueKey('content.add'), hot: true, label: 'cm_new_${b.name}'.tr, icon: Icons.add_rounded, onTap: () => _edit(context))
          : null,
      body: AdmSplit(
        children: (context, split) => [_list(split, open)],
        pane: open == null
            ? null
            : KeyedSubtree(
                key: ValueKey('content.pane.${b.name}.${open.id}'),
                child: _pane(context, open, onClose: () => setState(() => t.closed = true)),
              ),
      ),
    );
  }
}

/// Which lesson a new exercise goes to.
class ContentLessonSheet extends StatefulWidget {
  const ContentLessonSheet({super.key, required this.lessons});
  final List<ContentRow> lessons;

  @override
  State<ContentLessonSheet> createState() => _ContentLessonSheetState();
}

class _ContentLessonSheetState extends State<ContentLessonSheet> {
  int? _id;

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: 'cm_pick_lesson'.tr,
        subtitle: 'cm_pick_lesson_d'.tr,
        icon: Icons.auto_stories_rounded,
        footer: AppButton.primary(
          key: const ValueKey('content.lesson.next'),
          label: 'cm_next'.tr,
          expand: true,
          onPressed: _id == null ? null : () => Navigator.of(context).pop(_id),
        ),
        children: [
          if (widget.lessons.isEmpty)
            AppEmpty(icon: Icons.auto_stories_rounded, title: 'cm_e_nahwLessons'.tr, message: 'cm_no_lesson_d'.tr)
          else
            AppPicker<int>(
              label: 'cm_one_lesson'.tr,
              value: _id,
              hint: 'cm_choose'.tr,
              options: {
                for (final l in widget.lessons)
                  if (l.id != null) l.id!: [l.title.text, HubText.fields(l.raw, 'level_title').text].where((x) => x.isNotEmpty).join(' · '),
              },
              onChanged: (v) => setState(() => _id = v),
            ),
        ],
      );
}

/// The opened row: its text, its state, what can be done with it.
class ContentRowPane extends StatefulWidget {
  const ContentRowPane({
    super.key,
    required this.bank,
    required this.row,
    this.names,
    this.onClose,
    this.onEdit,
    this.onRemove,
    this.onHistory,
    this.onReview,
  });

  final ContentBank bank;
  final ContentRow row;
  final ContentLookups? names;
  final VoidCallback? onClose, onHistory;

  /// Null: this person may not, or the row cannot.
  final Future<void> Function()? onEdit, onRemove;
  final Future<void> Function(bool approve)? onReview;

  @override
  State<ContentRowPane> createState() => _ContentRowPaneState();
}

class _ContentRowPaneState extends State<ContentRowPane> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    await f();
    if (mounted) setState(() => _busy = false);
  }

  Widget _text(String label, String text) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AdmSecHeading(title: label),
        const SizedBox(height: AppSpace.xxs),
        UserText(text, style: AppType.body(context).copyWith(color: context.colors.textDark)),
      ]);

  List<Widget> _content() {
    final b = widget.bank, r = widget.row, m = r.raw;
    String? v(String k) => hubStrN(m[k]);
    AdmFact fact(String k, String value) => AdmFact(label: 'cm_f_$k'.tr, value: value);
    switch (b) {
      case ContentBank.reminders:
        return [
          ContentSacredText(row: r),
          if (r.ayah == null && r.hadith == null)
            AdmNoticeBanner(icon: Icons.error_outline_rounded, text: 'cm_unresolved'.tr, tone: context.colors.kit.error),
          if (v('note') != null) _text('cm_f_note'.tr, v('note')!),
        ];
      case ContentBank.quranNotes:
        return [
          fact('place', contentNotePlace(r, widget.names)),
          fact('lang', contentValueText('lang', m['lang'])),
          _text('cm_f_body'.tr, hubStr(m['body'])),
        ];
      case ContentBank.nahwRules:
        return [
          AdmFactGrid(facts: [
            fact('band', m['band'] == null ? 'cm_band_all'.tr : contentValueText('band', m['band'])),
            fact('level', contentValueText('level', hubInt(m['level'], 1))),
            AdmFact(label: 'cm_t_nahwLessons'.tr, value: appNumber(hubInt(m['lessons']))),
            AdmFact(label: 'cm_f_items'.tr, value: appNumber(hubInt(m['items']))),
            AdmFact(label: 'cm_f_key'.tr, value: hubStr(m['key']), ltr: true),
          ]),
          if (v('summary') != null) _text('cm_f_summary'.tr, v('summary')!),
        ];
      case ContentBank.nahwLessons:
        return [
          AdmFactGrid(facts: [
            fact('level_id', HubText.fields(m, 'level_title').text),
            fact('rule_key', widget.names?.name('rule_key', m['rule_key']) ?? hubStr(m['rule_key'])),
          ]),
          if (v('body_ar') != null) _text('cm_f_body_ar'.tr, v('body_ar')!),
          if (hubMaps(m['examples']) case final x when x.isNotEmpty) ...[
            AdmSecHeading(title: 'cm_f_examples'.tr),
            for (final e in x)
              AppInfoRow(
                e['surah'] == null ? Icons.edit_note_rounded : Icons.menu_book_rounded,
                e['surah'] == null
                    ? [hubStr(e['text']), hubStr(e['note'])].where((s) => s.isNotEmpty).join('\n')
                    : '${widget.names?.name('surah', e['surah']) ?? ''} ${appDigits('${e['ayah']}')}: ${hubStr(e['role'])}',
              ),
          ],
          if (hubMaps(m['mistakes']) case final x when x.isNotEmpty) ...[
            AdmSecHeading(title: 'cm_f_mistakes'.tr),
            for (final e in x)
              AdmFactGrid(facts: [
                AdmFact(label: 'cm_f_wrong'.tr, value: hubStr(e['wrong'])),
                AdmFact(label: 'cm_f_right'.tr, value: hubStr(e['right'])),
              ]),
          ],
        ];
      case ContentBank.nahwExercises:
        return [ContentExerciseView(raw: m)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bank, r = widget.row;
    final status = r.status ?? '';
    final (icon, tone) = ContentRowTile.mark(context, b, r.kind);
    final reader = contentNeedsReader(b, r.raw);
    final reviewNote = hubStrN(r.raw['review_note']);
    final review = widget.onReview, edit = widget.onEdit, remove = widget.onRemove;
    return AdmPane(
      leading: AdmGlyph(icon, tone),
      title: contentRowTitle(b, r),
      subtitle: contentBankName(b),
      tag: b.reviewed && status.isNotEmpty
          ? ContentStatusBadge(status)
          : AppStatusBadge(label: contentValueText('active', r.active), tone: r.active ? AppTone.success : AppTone.warning, dense: true),
      onClose: widget.onClose,
      children: [
        if (reader) ContentReaderBanner(bank: b, live: status == 'approved'),
        ..._content(),
        if (b.reviewed) AdmFact(label: 'cm_f_source_ref'.tr, value: r.sourceRef.isEmpty ? 'cm_no_source'.tr : r.sourceRef),
        if (reviewNote != null) AdmFact(label: 'cm_f_review_note'.tr, value: reviewNote),
        if (status == 'pending_review')
          if (review != null)
            AdmDecision(children: [
              Text((reader ? 'cm_decide_reader' : 'cm_decide').tr, style: AppType.meta(context)),
              Row(children: [
                Expanded(
                  child: AppButton.primary(
                    key: const ValueKey('content.approve'),
                    label: 'cm_approve'.tr,
                    icon: Icons.check_rounded,
                    expand: true,
                    onPressed: _busy ? null : () => _run(() => review(true)),
                  ),
                ),
                AppSpace.gapXs,
                Expanded(
                  child: AppButton.danger(
                    key: const ValueKey('content.reject'),
                    label: 'cm_reject'.tr,
                    dangerOutline: true,
                    expand: true,
                    onPressed: _busy ? null : () => _run(() => review(false)),
                  ),
                ),
              ]),
            ])
          else
            Text('cm_reader_who'.tr, style: AppType.meta(context)),
        if (b == ContentBank.nahwExercises && !kNahwEditableKinds.contains(r.kind)) Text('cm_order_only'.tr, style: AppType.meta(context)),
        AdmActions(children: [
          if (edit != null)
            AppButton.secondary(
                key: const ValueKey('content.edit'), label: 'cm_edit'.tr, icon: Icons.edit_outlined, size: AppButtonSize.sm, expand: true, onPressed: _busy ? null : () => _run(edit)),
          if (widget.onHistory != null)
            AppButton.secondary(label: 'cm_changes'.tr, icon: Icons.history_rounded, size: AppButtonSize.sm, expand: true, onPressed: widget.onHistory),
          if (remove != null)
            AppButton.danger(
              key: const ValueKey('content.remove'),
              label: (b == ContentBank.nahwExercises ? 'cm_off' : 'cm_remove').tr,
              icon: b == ContentBank.nahwExercises ? Icons.visibility_off_outlined : Icons.delete_outline_rounded,
              size: AppButtonSize.sm,
              dangerOutline: true,
              expand: true,
              onPressed: _busy ? null : () => _run(remove),
            ),
        ]),
      ],
    );
  }
}

/// A grammar exercise as the student sees it, with its right answer and the explanation.
class ContentExerciseView extends StatelessWidget {
  const ContentExerciseView({super.key, required this.raw});
  final Map<String, dynamic> raw;

  @override
  Widget build(BuildContext context) {
    final e = NahwExercise.from(raw);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('${nahwKindName(e.kind)} · ${nahwStageName(hubStr(raw['stage']))}', style: AppType.meta(context)),
      AppSpace.gapXs,
      UserText(hubStr(raw['prompt']), style: AppType.bodyStrong(context)),
      if (e.supported) ...[
        AppSpace.gapSm,
        IgnorePointer(child: NahwExerciseView(exercise: e, response: const NahwResponse(), checked: true, onChanged: (_) {})),
      ],
      if (hubStr(raw['explanation']).isNotEmpty) ...[
        AppSpace.gapSm,
        AdmFact(label: 'cm_f_explanation'.tr, value: hubStr(raw['explanation'])),
      ],
    ]);
  }
}
