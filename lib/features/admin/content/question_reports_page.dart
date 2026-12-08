// lib/features/admin/content/question_reports_page.dart — the questions students asked to hide: which question, how many
// of those who saw it asked, why, and their words (the server never says who). An admin hides it for everyone, keeps it,
// or corrects it in its own editor (the games item editor, the grammar exercise editor; a Quran test question is made from
// the stored text, so it is only hidden or kept). Nothing is hidden for everyone by itself.
//
//   QuestionReportsPage(openId:)   the queue; a notification opens it on one report (hubs/hub_links.dart)
//   QuestionReportPane             one report over plain values
//
// Server: ../back/docs/hubs/api_reports.md §3 (`learning.manage`). Kill switch `admin.content_manager`.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/features/games/admin/v4/bank_page.dart' show itemPromptText;
import 'package:flutter_education_app/features/games/admin/v4/editors/ed_kit.dart' show EdSelect, jint, jmap;
import 'package:flutter_education_app/features/games/admin/v4/editors/item_editor.dart' show ItemEditorPage;
import 'package:flutter_education_app/features/games/admin/v4/editors/item_preview.dart' show ItemPreviewCard;
import 'package:flutter_education_app/features/hubs/admin_content.dart';
import 'package:flutter_education_app/features/hubs/hubs_json.dart';
import 'package:flutter_education_app/features/hubs/question_report_api.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart' show QuranAttribution;
import 'package:flutter_education_app/features/hubs/sources_page.dart' show QuranSourceLine;
import 'package:flutter_education_app/features/nahw/admin/nahw_admin_page.dart' show NahwExerciseEditor;
import 'package:flutter_education_app/features/nahw/admin/nahw_exercise_draft.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText;

import '../adm_kit.dart';
import '../sup/sup_kit.dart';
import '../sup/sup_parts_d.dart' show SupConsequence, showSupConfirm;
import 'content_bank_page.dart' show ContentExerciseView;
import 'content_history_page.dart';
import 'content_parts.dart';
import 'content_words.dart';

const _statuses = ['waiting', 'open', 'decided'];
const _sources = ['game_item', 'nahw_exercise', 'quran_test'];

List<Map<String, dynamic>> _items(ReportedQuestion r) => hubMaps(r.question?['items']);

/// The question in one line.
String reportedQuestionTitle(ReportedQuestion r) {
  final q = r.question;
  if (q == null) return 'cm_q_gone'.tr;
  switch (r.source) {
    case 'game_item':
      final items = _items(r);
      final own = items.where((i) => hubStr(jmap(i['prompt'])[AppConfig.lang]).isNotEmpty).firstOrNull ?? items.firstOrNull;
      return own == null ? 'cm_q_gone'.tr : itemPromptText(own);
    case 'nahw_exercise':
      return hubStr(hubMap(q['exercise'])['prompt']);
    default:
      return '${contentWord('cm_qk_${q['kind']}', hubStr(q['kind']))}: ${HubText.fields(q, 'surah_name').text} ${appDigits(hubStr(q['ayah']))}';
  }
}

String _asked(int n, int viewers) => 'cm_q_share_d'
    .tr
    .replaceAll(
        '{n}',
        countText(n, ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students'))
    .replaceAll('{v}', appNumber(viewers));

class QuestionReportsPage extends StatefulWidget {
  const QuestionReportsPage({super.key, this.openId, this.api});

  /// A report to open at once (a notification's tap), whatever its state.
  final int? openId;
  final QuestionReportsAdminApi? api;

  @override
  State<QuestionReportsPage> createState() => _QuestionReportsPageState();
}

class _QuestionReportsPageState extends State<QuestionReportsPage> {
  late final QuestionReportsAdminApi _api = widget.api ?? QuestionReportsAdminApi();
  int _tab = 0, _gen = 0, _total = 0;
  String? _source, _error;
  List<ReportedQuestion> _rows = const [];
  Map<String, int> _counts = const {};
  ({int min, int share}) _rule = (min: 3, share: 30);
  bool _loading = true, _moreBusy = false, _hasMore = false, _closed = false;

  /// The open report and its detail (the words come with the detail only).
  late int? _open = widget.openId;
  final Map<int, ReportedQuestion> _details = {};
  String? _detailError;

  /// The wide layout of the last build (a notification opens a pushed pane on a phone).
  bool? _split;

  @override
  void initState() {
    super.initState();
    _load();
    final id = widget.openId;
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_split == false) _push(id);
      });
    }
  }

  Future<void> _load({bool more = false}) async {
    final gen = ++_gen;
    setState(() {
      _loading = !more;
      _moreBusy = more;
      _error = null;
    });
    try {
      final r = await _api.list(status: _statuses[_tab], source: _source, skip: more ? _rows.length : 0);
      if (!mounted || gen != _gen) return;
      setState(() {
        _rows = more ? [..._rows, ...r.page.items] : r.page.items;
        _total = r.page.total;
        _hasMore = r.page.hasMore;
        _counts = r.counts;
        _rule = (min: r.minReports, share: r.sharePercent);
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      setState(() => _error = contentErrorText(e));
      if (_rows.isNotEmpty) showAppNotice(_error!, error: true);
    } finally {
      if (mounted && gen == _gen) {
        setState(() {
          _loading = false;
          _moreBusy = false;
        });
      }
    }
  }

  final Set<int> _reading = {};

  Future<void> _detail(int id, {VoidCallback? then}) async {
    if (!_reading.add(id)) return;
    try {
      final d = await _api.detail(id);
      if (mounted) {
        setState(() {
          _details[id] = d;
          _detailError = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _detailError = contentErrorText(e));
    } finally {
      _reading.remove(id);
      then?.call();
    }
  }

  void _take(ReportedQuestion d) {
    if (!mounted) return;
    setState(() {
      _details[d.id] = d;
      _open = null;
    });
    unawaited(AttentionService.instance.refresh());
    _load();
  }

  // ── the decisions ──

  Future<ReportedQuestion?> _decide(BuildContext context, ReportedQuestion r, String decision) async {
    if (decision != 'edited') {
      final hide = decision == 'hidden';
      final ok = await showSupConfirm(
        context,
        title: (hide ? 'cm_q_hide_title' : 'cm_q_keep_title').tr,
        message: reportedQuestionTitle(r),
        confirmLabel: (hide ? 'cm_q_hide' : 'cm_q_keep').tr,
        icon: hide ? Icons.visibility_off_outlined : Icons.check_rounded,
        danger: hide,
        consequences: [
          SupConsequence((hide ? 'cm_q_hide_c1' : (r.decision == 'hidden' ? 'cm_q_keep_back' : 'cm_q_keep_c1')).tr, warn: hide),
          SupConsequence('cm_q_keep_c2'.tr),
        ],
      );
      if (!ok) return null;
    }
    try {
      final d = await _api.decide(r.id, decision);
      showAppNotice('cm_q_done_$decision'.tr);
      _take(d);
      return d;
    } catch (e) {
      showAppNotice(contentErrorText(e), error: true);
      return null;
    }
  }

  /// The question's own editor; saved = decided as corrected.
  Future<ReportedQuestion?> _edit(BuildContext context, ReportedQuestion r) async {
    var saved = false;
    if (r.source == 'nahw_exercise') {
      final raw = hubMap(r.question?['exercise']);
      final api = AdminContentApi();
      await showAppSheet<void>(
        context,
        (_) => NahwExerciseEditor(
          draft: NahwExerciseDraft.from(raw),
          onSave: (body) async {
            try {
              await api.update(ContentBank.nahwExercises, hubInt(raw['id']), body);
              saved = true;
              return null;
            } catch (e) {
              return contentErrorText(e);
            }
          },
        ),
      );
    } else {
      final items = _items(r);
      var id = items.isEmpty ? null : jint(items.first['id']);
      if (items.length > 1) {
        id = await showAppSheet<int>(
          context,
          (ctx) => AppSheetContent(title: 'cm_q_which'.tr, subtitle: 'cm_q_which_d'.tr, icon: Icons.translate_rounded, children: [
            for (final i in items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: AppButton.secondary(label: itemPromptText(i), expand: true, onPressed: () => Navigator.of(ctx).pop(jint(i['id']))),
              ),
          ]),
        );
      }
      if (id == null || !context.mounted) return null;
      saved = await Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => ItemEditorPage(itemId: id))) != null;
    }
    if (!saved || !context.mounted) return null;
    return _decide(context, r, 'edited');
  }

  bool _canEdit(ReportedQuestion r) => switch (r.source) {
        'game_item' => r.editable && !r.deleted && _items(r).isNotEmpty && !AppConfig.disableList.contains('admin.games_content'),
        'nahw_exercise' => r.editable && !r.deleted && kNahwEditableKinds.contains(hubStr(hubMap(r.question?['exercise'])['kind'])),
        _ => false,
      };

  // ── the report beside the list, or on its own page ──

  Widget _pane(BuildContext context, int id, {VoidCallback? onClose, VoidCallback? onDone, VoidCallback? onRead}) {
    final d = _details[id];
    final r = d ?? _rows.where((x) => x.id == id).firstOrNull;
    if (d == null && _detailError == null) unawaited(_detail(id, then: onRead));
    if (r == null) {
      return AdmPane(title: 'cm_q_one'.tr, onClose: onClose, children: [
        if (_detailError != null)
          AppErrorState(
            message: _detailError,
            onRetry: () {
              setState(() => _detailError = null);
              onRead?.call();
            },
          )
        else
          const AppListSkeleton(items: 3, padding: EdgeInsets.zero),
      ]);
    }
    final can = contentCanEdit();
    Future<void> run(Future<ReportedQuestion?> f) async {
      if (await f != null) onDone?.call();
    }

    return QuestionReportPane(
      key: ValueKey('report.pane.$id'),
      report: r,
      words: d != null,
      rule: _rule,
      onClose: onClose,
      onDecide: !can ? null : (x) => run(_decide(context, r, x)),
      onEdit: can && _canEdit(r) ? () => run(_edit(context, r)) : null,
      onHistory: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ContentHistoryPage(table: 'question_stats', rowId: '$id'))),
    );
  }

  void _push(int id) {
    admPushPane<void>(
      context,
      title: 'cm_q_one'.tr,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => _pane(
          ctx,
          id,
          onRead: () {
            if (ctx.mounted) set(() {});
          },
          onDone: () {
            if (ctx.mounted) Navigator.of(ctx).maybePop();
          },
        ),
      ),
    );
  }

  Widget _row(ReportedQuestion r, bool split, int? open) {
    final top = (r.reasons.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(2);
    final hot = r.reports >= _rule.min && r.share > _rule.share;
    return AdmPickRow(
      key: ValueKey('report.row.${r.id}'),
      leading: AdmGlyph(_icon(r.source), _tone(context, r.source)),
      title: reportedQuestionTitle(r),
      tags: [
        AppStatusBadge(label: 'cm_qs_${r.source}'.tr, dense: true),
        if (r.decision != null && r.status == 'decided') AppStatusBadge(label: 'cm_qd_${r.decision}'.tr, tone: _decisionTone(r.decision), dense: true),
      ],
      line: top.map((e) => '${'hub_hide_r_${e.key}'.tr} (${appNumber(e.value)})').join(AppConfig.lang == 'ar' ? '، ' : ', '),
      end: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        AppStatusBadge(label: appPercent(r.share.round()), tone: hot ? AppTone.danger : AppTone.neutral, dense: true),
        const SizedBox(height: AppSpace.xxs),
        Text('cm_q_of'.tr.replaceAll('{n}', appNumber(r.reports)).replaceAll('{v}', appNumber(r.viewers)), style: AppType.meta(context)),
      ]),
      selected: split && r.id == open,
      onTap: () {
        if (_detailError != null) setState(() => _detailError = null);
        if (split) {
          setState(() {
            _open = r.id;
            _closed = false;
          });
        } else {
          _push(r.id);
        }
      },
    );
  }

  Widget _list(bool split, int? open) => AdmListCard(children: [
        AppTabs(
          key: const ValueKey('report.tabs'),
          expand: true,
          items: [for (final s in _statuses) AppTabItem('cm_qt_$s'.tr, count: s == 'decided' ? null : _counts[s])],
          index: _tab,
          onChanged: (i) {
            setState(() {
              _tab = i;
              _rows = const [];
              _open = null;
              _closed = false;
            });
            _load();
          },
        ),
        EdSelect<String>(
          key: const ValueKey('report.source'),
          label: 'cm_q_from'.tr,
          value: _source ?? '',
          options: [('', 'cm_all'.tr), for (final s in _sources) (s, 'cm_qs_$s'.tr)],
          onChanged: (v) {
            setState(() {
              _source = v.isEmpty ? null : v;
              _rows = const [];
              _open = null;
            });
            _load();
          },
        ),
        if (_error != null && _rows.isEmpty)
          AppErrorState(message: _error, onRetry: _load)
        else if (_loading && _rows.isEmpty)
          const AppListSkeleton(padding: EdgeInsets.zero)
        else if (_rows.isEmpty)
          AppEmpty(icon: Icons.task_alt_rounded, title: 'cm_qe_${_statuses[_tab]}'.tr, message: 'cm_qe_d'.tr)
        else ...[
          for (final r in _rows) _row(r, split, open),
          if (_hasMore) Center(child: AppButton.secondary(label: 'cm_show_more'.tr, busy: _moreBusy, onPressed: _moreBusy ? null : () => _load(more: true))),
        ],
      ]);

  @override
  Widget build(BuildContext context) {
    final open = _closed ? null : _open ?? _rows.firstOrNull?.id;
    final waiting = _counts['waiting'];
    return AdmPage(
      pageKey: const ValueKey(kContentManagerFeature),
      title: 'cm_p_reports'.tr,
      kicker: 'cm_p_reports'.tr,
      headline: waiting == null || waiting == 0
          ? 'cm_ph_reports'.tr
          : countText(waiting,
              ar1: 'سؤال واحد ينتظر قرارك',
              ar2: 'سؤالان ينتظران قرارك',
              arFew: '{n} أسئلة تنتظر قرارك',
              arMany: '{n} سؤالًا ينتظر قرارك',
              en1: 'One question waits for your decision',
              en: '{n} questions wait for your decision'),
      subtitle: 'cm_pl_reports'.tr.replaceAll('{share}', appPercent(_rule.share)).replaceAll('{n}', appNumber(_rule.min)),
      width: AppWidth.full,
      ride: true,
      onRefresh: _load,
      actions: [
        SupHeroButton(
          label: 'cm_history'.tr,
          icon: Icons.history_rounded,
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ContentHistoryPage(table: 'question_stats'))),
        ),
      ],
      stats: [
        AppHeroStat(value: waiting == null ? '—' : appNumber(waiting), label: 'cm_qt_waiting'.tr),
        AppHeroStat(value: _loading && _rows.isEmpty ? '—' : appNumber(_total), label: 'cm_q_stat_list'.tr),
      ],
      body: LayoutBuilder(builder: (context, box) {
        return AdmSplit(
          pane: open == null ? null : _pane(context, open, onClose: () => setState(() => _closed = true)),
          children: (context, split) {
            _split = split;
            return [_list(split, open)];
          },
        );
      }),
    );
  }
}

IconData _icon(String source) => switch (source) {
      'nahw_exercise' => Icons.spellcheck_rounded,
      'quran_test' => Icons.menu_book_rounded,
      _ => Icons.sports_esports_rounded,
    };

KitTone _tone(BuildContext context, String source) {
  final k = context.colors.kit;
  return switch (source) {
    'nahw_exercise' => k.accent(AppAccent.sky),
    'quran_test' => k.ok,
    _ => k.accent(AppAccent.grape),
  };
}

AppTone _decisionTone(String? d) => switch (d) {
      'hidden' => AppTone.danger,
      'edited' => AppTone.info,
      _ => AppTone.success,
    };

/// One reported question: the question with its answer, the share, the reasons, the students' words, the decision.
class QuestionReportPane extends StatefulWidget {
  const QuestionReportPane({
    super.key,
    required this.report,
    this.words = true,
    this.rule = (min: 3, share: 30),
    this.onClose,
    this.onDecide,
    this.onEdit,
    this.onHistory,
  });

  final ReportedQuestion report;

  /// The detail is here (false: only the list's row so far).
  final bool words;
  final ({int min, int share}) rule;
  final VoidCallback? onClose, onHistory;

  /// `hidden` | `kept`. Null: this person may not decide.
  final Future<void> Function(String decision)? onDecide;

  /// Null: nothing to correct, or its editor is off.
  final Future<void> Function()? onEdit;

  @override
  State<QuestionReportPane> createState() => _QuestionReportPaneState();
}

class _QuestionReportPaneState extends State<QuestionReportPane> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    await f();
    if (mounted) setState(() => _busy = false);
  }

  List<Widget> _question(BuildContext context) {
    final r = widget.report, q = r.question;
    if (q == null || r.deleted) {
      return [AdmNoticeBanner(icon: Icons.delete_outline_rounded, text: 'cm_q_gone_d'.tr, tone: context.colors.kit.warn)];
    }
    switch (r.source) {
      case 'game_item':
        return [
          for (final i in _items(r)) ItemPreviewCard(item: i, resolved: i['resolved'] is Map ? jmap(i['resolved']) : null, checking: !widget.words && i['resolved'] == null),
        ];
      case 'nahw_exercise':
        final lesson = HubText.fields(hubMap(q['lesson']), 'title').text;
        return [
          if (lesson.isNotEmpty) AdmFact(label: 'cm_one_lesson'.tr, value: lesson),
          ContentExerciseView(raw: hubMap(q['exercise'])),
        ];
      default:
        return [
          ContentAyat([for (final a in hubMaps(q['ayat'])) (ayah: hubInt(a['ayah']), text: hubStr(a['text']))]),
          QuranSourceLine(source: QuranAttribution.from(q['attribution'])),
          Text('cm_q_quran_fixed'.tr, style: AppType.meta(context)),
        ];
    }
  }

  Widget _reasons(BuildContext context) {
    final r = widget.report;
    final list = r.reasons.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final e in list) ...[
        Row(children: [
          Expanded(child: Text('hub_hide_r_${e.key}'.tr, style: AppType.body(context).copyWith(color: context.colors.textDark))),
          Text(appNumber(e.value), style: AppType.bodyStrong(context)),
        ]),
        const SizedBox(height: AppSpace.xxs),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: r.reports == 0 ? 0 : (e.value / r.reports).clamp(0, 1).toDouble(),
              minHeight: AppSpace.xs,
              color: context.colors.kit.primaryTone.color,
              backgroundColor: context.colors.kit.track,
            ),
          ),
        ),
        AppSpace.gapXs,
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    final decide = widget.onDecide, edit = widget.onEdit;
    final hot = r.reports >= widget.rule.min && r.share > widget.rule.share;
    final k = context.colors.kit;
    return AdmPane(
      leading: AdmGlyph(_icon(r.source), _tone(context, r.source)),
      title: reportedQuestionTitle(r),
      subtitle: ['cm_qs_${r.source}'.tr, if (r.lastReportAt != null) mdAgo(r.lastReportAt)].join(' · '),
      tag: r.decision == null ? null : AppStatusBadge(label: 'cm_qd_${r.decision}'.tr, tone: _decisionTone(r.decision), dense: true),
      onClose: widget.onClose,
      children: [
        AdmNoticeBanner(
          icon: Icons.group_outlined,
          tone: hot ? k.error : k.accent(AppAccent.sky),
          text: '${appPercent(r.share.round())}: ${_asked(r.reports, r.viewers)}',
        ),
        AdmSecHeading(title: 'cm_q_question'.tr),
        ..._question(context),
        AdmSecHeading(title: 'cm_q_why'.tr),
        _reasons(context),
        AdmSecHeading(title: 'cm_q_words'.tr, note: 'cm_q_nameless'.tr),
        if (!widget.words)
          const AppListSkeleton(items: 1, withAvatar: false, padding: EdgeInsets.zero)
        else if (r.notes.isEmpty)
          Text('cm_q_no_words'.tr, style: AppType.meta(context))
        else
          for (final n in r.notes)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              decoration: BoxDecoration(color: k.track, borderRadius: BorderRadius.circular(AppRadius.control)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                UserText(n.note, style: AppType.body(context).copyWith(color: context.colors.textDark)),
                Text('${'hub_hide_r_${n.reason}'.tr} · ${_day(n.day)}', style: AppType.meta(context)),
              ]),
            ),
        if (r.reviewedAt != null)
          AdmFactGrid(facts: [
            AdmFact(label: 'cm_q_decided_by'.tr, value: r.reviewedBy ?? '—'),
            AdmFact(label: 'cm_q_decided_at'.tr, value: appDigits(AppTime.dateTime(r.reviewedAt!))),
          ]),
        if (decide != null)
          AdmDecision(children: [
            Text((edit == null ? 'cm_q_decide_two' : 'cm_q_decide').tr, style: AppType.meta(context)),
            if (edit != null)
              AppButton.primary(
                key: const ValueKey('report.edit'),
                label: 'cm_q_edit'.tr,
                icon: Icons.edit_outlined,
                expand: true,
                onPressed: _busy ? null : () => _run(edit),
              ),
            Row(children: [
              Expanded(
                child: AppButton.secondary(
                  key: const ValueKey('report.keep'),
                  label: (r.decision == 'hidden' ? 'cm_q_show_again' : 'cm_q_keep').tr,
                  icon: Icons.check_rounded,
                  expand: true,
                  onPressed: _busy || r.decision == 'kept' && r.status == 'decided' ? null : () => _run(() => decide('kept')),
                ),
              ),
              AppSpace.gapXs,
              Expanded(
                child: AppButton.danger(
                  key: const ValueKey('report.hide'),
                  label: 'cm_q_hide'.tr,
                  icon: Icons.visibility_off_outlined,
                  dangerOutline: true,
                  expand: true,
                  onPressed: _busy || r.decision == 'hidden' ? null : () => _run(() => decide('hidden')),
                ),
              ),
            ]),
          ])
        else
          Text('cm_403'.tr, style: AppType.meta(context)),
        if (widget.onHistory != null && r.reviewedAt != null)
          Align(alignment: AlignmentDirectional.centerStart, child: AdmLink(label: 'cm_changes'.tr, onTap: widget.onHistory!)),
      ],
    );
  }

  static String _day(String ymd) {
    final d = DateTime.tryParse(ymd);
    return d == null ? ymd : appDigits(AppTime.wall(d, pattern: 'd MMM'));
  }
}
