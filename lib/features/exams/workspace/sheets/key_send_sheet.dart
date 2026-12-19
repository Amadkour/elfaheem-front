// «إرسال نموذج الإجابة» (exams redesign P6, DESIGN T09): who receives it, with or without the explanations, what it
// blocks, a preview of exactly what one student gets, and one button that says how many it goes to.
//
//   KeySendPanel     plain values; pops a [KeySendPick]. Laid out by test/ui/exam_ws_key_send_layout_test.dart
//   openKeySend(…)   reads the round's students when the caller has no board yet, shows the panel, then sends:
//                    · everyone   `{all, graded_only, explain}`: the ones still waiting follow when they are graded
//                    · chosen     `{attempt_ids, explain}`
//                    · an earlier round  `{all, round, …}`, and `confirm_leak` after the question when the current
//                      round still sits the exam (409 `round_running`)
//   The 409s of the current round (`exam_not_over`, `review_pending`) are `runKeySend`'s (exam_answer_key_send_sheet.dart).
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key_send_sheet.dart' show KeyFlowEnd, runKeySend;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show ResultAnswer;
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/ws_sheet_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_data.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/student_paper_data.dart' show paperNum, paperTone;
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// One student the model answer can go to.
class KeyPerson {
  const KeyPerson({required this.attemptId, required this.name, this.graded = true, this.sent = false});
  final int attemptId;
  final String name;

  /// false: their marking is not complete; they receive it when it is.
  final bool graded;
  final bool sent;

  static List<KeyPerson> of(ResultsBoard b) => [
        for (final e in b.stats.entries)
          if (e.attemptId != null && !e.imported)
            KeyPerson(attemptId: e.attemptId!, name: e.name, graded: e.graded, sent: e.keySent || (b.keyRelease.all && e.graded)),
      ];
}

/// What the panel answers.
class KeySendPick {
  const KeySendPick({required this.explain, this.attemptIds, this.again = false});

  /// Null = everyone who is graded.
  final List<int>? attemptIds;
  final bool explain;

  /// Everybody has it already: only the notice goes again.
  final bool again;
  bool get all => attemptIds == null;
}

class KeySendPanel extends StatefulWidget {
  const KeySendPanel({
    super.key,
    required this.subtitle,
    required this.people,
    this.onlyOne,
    this.explain = true,
    this.canChoose = true,
    this.publishes = false,
    this.onPreview,
  });

  /// «اختبار الوحدة الثانية · الدفعة الحالية».
  final String subtitle;
  final List<KeyPerson> people;

  /// Opened from one student's paper: no «لمن؟», only them.
  final KeyPerson? onlyOne;
  final bool explain;

  /// false for an earlier round: the server sends it to the whole round.
  final bool canChoose;

  /// Sending to everyone publishes the results too (they are not published yet).
  final bool publishes;

  /// Opens what one student will get; null hides the button. [chosen] = the first ticked one.
  final void Function(BuildContext context, KeyPerson? chosen)? onPreview;

  @override
  State<KeySendPanel> createState() => _KeySendPanelState();
}

class _KeySendPanelState extends State<KeySendPanel> {
  late bool _explain = widget.explain;
  bool _choose = false;
  final _ids = <int>{};
  String _query = '';

  List<KeyPerson> get _ready => [for (final p in widget.people) if (p.graded && !p.sent) p];
  int get _waiting => widget.people.where((p) => !p.graded && !p.sent).length;
  int get _have => widget.people.where((p) => p.sent).length;
  bool get _allHaveIt => _ready.isEmpty && _have > 0;

  int get _count => widget.onlyOne != null
      ? 1
      : _choose
          ? _ids.length
          : (_allHaveIt ? _have : _ready.length);

  void _send() {
    final one = widget.onlyOne;
    Navigator.of(context).pop(KeySendPick(
      explain: _explain,
      attemptIds: one != null ? [one.attemptId] : (_choose ? (_ids.toList()..sort()) : null),
      again: one == null && !_choose && _allHaveIt,
    ));
  }

  String get _allLine {
    if (_allHaveIt) return xwCount(_have, 'xw_p6_key_all_have_it');
    return [xwCount(_ready.length, 'xw_p6_key_all_now'), if (_waiting > 0) xwCount(_waiting, 'xw_p6_key_all_later')].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final one = widget.onlyOne;
    final KeyPerson? chosen = one ?? (_choose ? widget.people.where((p) => _ids.contains(p.attemptId)).firstOrNull : null);
    final label = one != null
        ? xwFill('xw_p6_key_send_one', {'name': one.name})
        : _count == 0
            ? xw('xw_p6_key_send')
            : xwCount(_count, !_choose && _allHaveIt ? 'xw_p6_key_again' : 'xw_p6_key_send_n');
    return AppSheetContent(
      icon: Icons.key_rounded,
      title: xw('xw_p6_key_title'),
      subtitle: widget.subtitle,
      footer: WsSheetButtons(
        primary: (expand) => AppButton.hot(
            key: const ValueKey('xw.key.send'), label: label, icon: Icons.send_rounded, expand: expand, onPressed: _count == 0 ? null : _send),
        secondary: widget.onPreview == null || (widget.people.isEmpty && one == null)
            ? null
            : (expand) => AppButton.secondary(
                key: const ValueKey('xw.key.preview'),
                label: xw('xw_p6_key_preview'),
                icon: Icons.visibility_outlined,
                expand: expand,
                onPressed: () => widget.onPreview!(context, chosen)),
      ),
      children: [
        if (one == null) ...[
          Text(xw('xw_p6_key_who'), style: AppType.bodyStrong(context)),
          AppSpace.gapXs,
          WsRadioCard(
            key: const ValueKey('xw.key.all'),
            title: xw('xw_p6_key_all'),
            line: _allLine,
            selected: !_choose,
            enabled: _ready.isNotEmpty || _allHaveIt,
            onTap: () => setState(() => _choose = false),
          ),
          if (widget.canChoose) ...[
            AppSpace.gapXs,
            WsRadioCard(
              key: const ValueKey('xw.key.choose'),
              title: xw('xw_p6_key_choose'),
              line: xw('xw_p6_key_choose_line'),
              selected: _choose,
              onTap: () => setState(() => _choose = true),
            ),
          ],
          if (_choose) ...[AppSpace.gapXs, _picker(context)],
          AppSpace.gapSm,
        ],
        AppSwitchTile(
          key: const ValueKey('xw.key.explain'),
          title: xw('xw_p6_key_explain'),
          subtitle: xw('xw_p6_key_explain_line'),
          value: _explain,
          onChanged: (v) => setState(() => _explain = v),
        ),
        AppSpace.gapXs,
        if (widget.publishes && one == null && !_choose) ...[
          WsNote(key: const ValueKey('xw.key.publishes'), icon: Icons.campaign_outlined, text: xw('xw_p6_key_publishes'), tone: kit.primaryTone),
          AppSpace.gapXs,
        ],
        WsNote(
            icon: Icons.notifications_none_rounded,
            text: xw(one == null ? 'xw_p6_key_delivery' : 'xw_p6_key_delivery_one'),
            tone: kit.accent(AppAccent.sky)),
        AppSpace.gapXs,
        WsNote(icon: Icons.warning_amber_rounded, text: xw('xw_p6_key_blocks'), tone: kit.warn),
      ],
    );
  }

  Widget _picker(BuildContext context) {
    final c = context.colors;
    final q = _query.trim().toLowerCase();
    final shown = [for (final p in widget.people) if (q.isEmpty || p.name.toLowerCase().contains(q)) p];
    final open = [for (final p in shown) if (p.graded) p.attemptId];
    final all = open.isNotEmpty && open.every(_ids.contains);
    return AppCard(
      variant: AppCardVariant.flat,
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppSearchField(
            key: const ValueKey('xw.key.search'), hint: xw('xw_p6_search'), debounce: Duration.zero, onChanged: (v) => setState(() => _query = v)),
        Row(children: [
          Expanded(child: Text(xwCount(_ids.length, 'xw_p6_key_chosen_n'), style: AppType.meta(context))),
          AppButton.link(
            key: const ValueKey('xw.key.selectAll'),
            label: xw(all ? 'xw_p6_select_none' : 'xw_p6_select_all'),
            onPressed: open.isEmpty ? null : () => setState(() => all ? _ids.removeAll(open) : _ids.addAll(open)),
          ),
        ]),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: AppTouch.min * 5),
          child: shown.isEmpty
              ? Padding(padding: const EdgeInsets.all(AppSpace.sm), child: Text(xw('xw_p6_no_match'), style: AppType.meta(context)))
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: shown.length,
                  itemBuilder: (_, i) {
                    final p = shown[i];
                    final on = _ids.contains(p.attemptId);
                    return Semantics(
                      checked: on,
                      enabled: p.graded,
                      child: InkWell(
                        key: ValueKey('xw.key.person.${p.attemptId}'),
                        borderRadius: AppRadius.chipAll,
                        onTap: p.graded ? () => setState(() => on ? _ids.remove(p.attemptId) : _ids.add(p.attemptId)) : null,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: AppTouch.min),
                          child: Row(children: [
                            Icon(on ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                                size: AppIconSize.lg, color: on ? c.primary : (p.graded ? c.textMedium : c.divider)),
                            AppSpace.gapXs,
                            // the state goes under a name that leaves it no room
                            Expanded(
                              child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: AppSpace.xs,
                                  children: [
                                    Text(p.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppType.row(context).copyWith(color: p.graded ? null : c.textMedium)),
                                    if (!p.graded || p.sent)
                                      Text(xw(p.sent ? 'xw_p6_key_sent' : 'xw_p6_waiting'),
                                          style: AppType.meta(context).copyWith(color: p.sent ? c.kit.ok.ink : c.textMedium)),
                                  ]),
                            ),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

/// The answers, or why they could not be read.
typedef KeyPreviewAnswers = ({List<ResultAnswer> answers, String? error});

/// What a student will get, next to their own answers; a menu to look at another student.
class KeyPreviewSheet extends StatefulWidget {
  const KeyPreviewSheet({super.key, required this.people, required this.first, required this.load});
  final List<KeyPerson> people;
  final KeyPerson first;
  final Future<KeyPreviewAnswers> Function(int attemptId) load;

  @override
  State<KeyPreviewSheet> createState() => _KeyPreviewSheetState();
}

class _KeyPreviewSheetState extends State<KeyPreviewSheet> {
  late int _id = widget.first.attemptId;
  KeyPreviewAnswers? _view;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = _id;
    if (_view != null) setState(() => _view = null);
    final v = await widget.load(id);
    if (mounted && id == _id) setState(() => _view = v);
  }

  @override
  Widget build(BuildContext context) {
    final v = _view;
    final people = widget.people.any((p) => p.attemptId == widget.first.attemptId) ? widget.people : [widget.first, ...widget.people];
    return AppSheetContent(icon: Icons.visibility_outlined, title: xw('xw_p6_key_preview_title'), subtitle: xw('xw_p6_key_preview_line'), children: [
      if (people.length > 1)
        AppDropdown<int>(
          key: const ValueKey('xw.key.preview.who'),
          value: _id,
          items: [for (final p in people) DropdownMenuItem(value: p.attemptId, child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis))],
          onChanged: (x) {
            if (x == null || x == _id) return;
            _id = x;
            _load();
          },
        )
      else
        Text(widget.first.name, style: AppType.section(context)),
      AppSpace.gapMd,
      if (v == null)
        const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero)
      else if (v.error != null)
        AppErrorState(message: v.error!, onRetry: _load)
      else if (v.answers.isEmpty)
        AppEmpty(icon: Icons.inbox_outlined, title: xw('xw_p6_paper_empty'))
      else
        for (final (i, a) in v.answers.indexed) ...[
          if (i > 0) const Divider(height: AppSpace.xl),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text('${appDigits('${i + 1}')}. ${a.prompt}', style: AppType.bodyStrong(context))),
            if (a.max != null) ...[
              AppSpace.gapXs,
              Text('${paperNum(a.score)} / ${paperNum(a.max)}', style: AppType.meta(context)),
            ],
          ]),
          AppSpace.gapXs,
          AnswerPair(
            phoneToggle: false,
            answer: a.yourAnswerText == '—' ? '' : a.yourAnswerText,
            answerTitle: xw('xw_p6_key_your_answer'),
            model: a.modelAnswer ?? a.correctText,
            modelTitle: xw('xw_p6_key_right_answer'),
            tone: paperTone(score: a.score, max: a.max, empty: a.yourAnswerText == '—'),
          ),
          if ((a.explanation ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(a.explanation!, style: AppType.meta(context)),
          ],
        ],
    ]);
  }
}

/// Opens what [person] (default: the first graded one) gets.
Future<void> openKeyPreview(BuildContext context, {required List<KeyPerson> people, KeyPerson? person, ExamAnswerKeyApi? api}) async {
  final ready = [for (final p in people) if (p.graded) p];
  final first = person ?? ready.firstOrNull ?? people.firstOrNull;
  if (first == null) return;
  final keys = api ?? ExamAnswerKeyApi();
  await showWsSheet<void>(
      context,
      (_) => KeyPreviewSheet(
            people: ready,
            first: first,
            load: (id) async {
              final r = await keys.keyView(id);
              return (answers: r.ok ? keyViewAnswers(r.map) : const <ResultAnswer>[], error: r.ok ? null : keyCodeText(r));
            },
          ));
}

/// The panel while the round's students are read.
class _KeySendHost extends StatefulWidget {
  const _KeySendHost({required this.load, required this.panel, required this.subtitle});
  final Future<ResultsBoard> Function() load;
  final Widget Function(ResultsBoard board) panel;
  final String subtitle;

  @override
  State<_KeySendHost> createState() => _KeySendHostState();
}

class _KeySendHostState extends State<_KeySendHost> {
  ResultsBoard? _board;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final b = await widget.load();
      if (mounted) setState(() => _board = b);
    } on ResultsFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _board;
    if (b != null) return widget.panel(b);
    return AppSheetContent(icon: Icons.key_rounded, title: xw('xw_p6_key_title'), subtitle: widget.subtitle, children: [
      if (_error != null)
        AppErrorState(message: _error!, onRetry: _load)
      else
        const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero),
    ]);
  }
}

/// How the flow ended: `sent` = reload; `review` = the teacher chose to grade what is open first.
enum KeySendEnd { sent, review, none }

/// T09 end to end. [board] = the students already on screen (else they are read); [round] = an earlier round (null =
/// the current one); [onlyOne] = from one student's paper.
Future<KeySendEnd> openKeySend(
  BuildContext context, {
  required int examId,
  required String title,
  ResultsBoard? board,
  int? round,
  String roundLabel = '',
  KeyPerson? onlyOne,
  bool published = true,
  bool examClosed = true,
  ResultsHubApi? hub,
  ExamAnswerKeyApi? api,
}) async {
  final keys = api ?? ExamAnswerKeyApi();
  final results = hub ?? ResultsHubApi();
  final subtitle = onlyOne != null ? title : '$title · ${roundLabel.isEmpty ? xw('xw_p6_round_now') : roundLabel}';
  var people = <KeyPerson>[];
  Widget panel(ResultsBoard? b) {
    people = b == null ? [?onlyOne] : KeyPerson.of(b);
    return KeySendPanel(
      subtitle: subtitle,
      people: people,
      onlyOne: onlyOne,
      explain: b == null || b.keyRelease.explain || !b.keyRelease.any,
      canChoose: round == null,
      publishes: !published,
      onPreview: (context, chosen) => openKeyPreview(context, people: people, person: chosen, api: keys),
    );
  }

  final pick = await showWsSheet<KeySendPick>(
      context,
      (_) => onlyOne != null || board != null
          ? panel(onlyOne != null ? null : board)
          : _KeySendHost(
              subtitle: subtitle, load: () async => (await ResultsLoader(examId, api: results).load(round: round)).board(), panel: panel));
  if (pick == null || !context.mounted) return KeySendEnd.none;
  // «كل من صُحّحت ورقته»: with someone still waiting the server wants graded_only; they follow when they are graded
  final waiting = people.any((p) => !p.graded);
  if (round != null) return _sendRound(context, results, examId, round, roundLabel, explain: pick.explain, gradedOnly: waiting);
  final r = await runKeySend(context,
      examId: examId,
      api: keys,
      authoring: ExamAuthoringApi(),
      attemptIds: pick.attemptIds,
      all: pick.all,
      gradedOnly: pick.all && waiting,
      explain: pick.explain,
      notifyAgain: pick.again,
      examClosed: examClosed);
  return switch (r.end) { KeyFlowEnd.sent => KeySendEnd.sent, KeyFlowEnd.goToReview => KeySendEnd.review, _ => KeySendEnd.none };
}

Future<KeySendEnd> _sendRound(BuildContext context, ResultsHubApi api, int examId, int round, String name,
    {required bool explain, required bool gradedOnly, bool confirmLeak = false}) async {
  final r = await api.sendRoundKey(examId, round, explain: explain, gradedOnly: gradedOnly, confirmLeak: confirmLeak);
  if (!context.mounted) return KeySendEnd.none;
  if (r.ok) {
    final o = KeySendOutcome.fromJson(r.map);
    showAppNotice(o.text, error: o.mailFailed);
    return KeySendEnd.sent;
  }
  if (r.code == 'round_running' && !confirmLeak) {
    final ok = await appConfirm(context, danger: true, message: xwFill('xw_p6_key_leak', {'round': name}), confirmLabel: xw('xw_fix_confirm_leak'));
    if (!ok || !context.mounted) return KeySendEnd.none;
    return _sendRound(context, api, examId, round, name, explain: explain, gradedOnly: gradedOnly, confirmLeak: true);
  }
  if (r.code == 'review_pending' && !gradedOnly) {
    return _sendRound(context, api, examId, round, name, explain: explain, gradedOnly: true, confirmLeak: confirmLeak);
  }
  showAppNotice(keyCodeText(r), error: true);
  return KeySendEnd.none;
}
