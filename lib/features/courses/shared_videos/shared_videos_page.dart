// lib/features/courses/shared_videos/shared_videos_page.dart — the course's «فيديوهات مُشاركة» page (D-2331 …
// D-2333): every live guest link of the course in one list (hero figures, filters, search over 8), with Copy, Share
// and ⋮ (edit the expiry · access code · add to the class · revoke · delete the video), plus the two sheets.
//
//   openSharedVideos(context, courseId:, courseName:)      pushes the page (the classes card's entry, G4)
//   SharedVideosPage(courseId:, courseName:, api:)         ONE list call on open, pull to refresh, no timer; every
//                                                          change updates its row from the server's answer
//   showSharedVideoExpirySheet / showSharedVideoCodeSheet  the sheets; the plain code lives only in the code sheet
//
// Kill switches: `materials.shared_videos` (the page's BasePage key shows "coming soon"), `materials.guest_code`
// (hides set / change; Remove stays on a coded link). Strings `sv_*` (docs/teacher-home/strings/G3.json).
// Tests: test/ui/shared_videos_test.dart, golden test/visual/shared_videos_golden_test.dart.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_share_sheet.dart' show AppLinkKind, appLinkKindLabel, kShareLinksKey, showAppShareSheet;
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart' show ClSheet;
import 'package:flutter_education_app/features/courses/shared_videos/shared_videos_api.dart';
import 'package:flutter_education_app/features/courses/shared_videos/shared_videos_parts.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2HeroPage, T2Scope;

/// Pushes the course's «فيديوهات مُشاركة».
Future<void> openSharedVideos(BuildContext context, {required int courseId, required String courseName, SharedVideosApi? api}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/shared_videos'),
      builder: (_) => SharedVideosPage(courseId: courseId, courseName: courseName, api: api),
    ));

class SharedVideosPage extends StatefulWidget {
  const SharedVideosPage({super.key, required this.courseId, required this.courseName, this.api});

  final int courseId;
  final String courseName;
  final SharedVideosApi? api;

  /// Search shows above this many links.
  static const int searchFrom = 8;

  @override
  State<SharedVideosPage> createState() => _SharedVideosPageState();
}

class _SharedVideosPageState extends State<SharedVideosPage> {
  late final SharedVideosApi _api = widget.api ?? RemoteSharedVideosApi();
  List<SharedVideo> _items = const [];
  bool _loading = true;
  String? _error;
  final Set<int> _busy = {};
  SharedVideoFilter _filter = SharedVideoFilter.all;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _api.list(widget.courseId);
      if (!mounted) return;
      setState(() {
        _items = r;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = sharedVideoErrorText(e);
      });
    }
  }

  void _put(SharedVideo v) {
    if (!mounted) return;
    setState(() => _items = [for (final x in _items) x.id == v.id ? v : x]);
  }

  void _drop(int id) {
    if (!mounted) return;
    setState(() => _items = [for (final x in _items) if (x.id != id) x]);
  }

  /// Runs [call] with the row busy; a failure is a toast.
  Future<bool> _run(int id, Future<void> Function() call) async {
    setState(() => _busy.add(id));
    try {
      await call();
      return true;
    } catch (e) {
      showAppNotice(sharedVideoErrorText(e), error: true);
      return false;
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _copy(SharedVideo v) async {
    await Clipboard.setData(ClipboardData(text: v.link));
    showAppNotice(v.hasCode ? 'sv_copied_coded'.tr : 'sv_copied'.tr);
  }

  void _share(SharedVideo v) {
    final (kind, icon) = appLinkKindLabel(AppLinkKind.video);
    showAppShareSheet(context,
        url: v.link,
        title: v.title.isEmpty ? 'sv_untitled'.tr : v.title,
        kind: kind,
        icon: icon,
        hint: v.hasCode ? 'sv_share_hint_coded'.tr : 'sv_share_hint'.tr);
  }

  Future<void> _expiry(SharedVideo v) async {
    final r = await showSharedVideoExpirySheet(context, video: v, api: _api);
    if (r != null) _put(r);
  }

  Future<void> _code(SharedVideo v) => showSharedVideoCodeSheet(context, video: v, api: _api, onChanged: _put);

  Future<void> _revoke(SharedVideo v) async {
    if (!await appConfirm(context, message: 'sv_revoke_confirm'.tr, danger: true, confirmLabel: 'sv_act_revoke'.tr)) return;
    if (await _run(v.id, () => _api.revoke(v.id))) {
      _drop(v.id);
      showAppNotice('sv_revoked'.tr);
    }
  }

  Future<void> _addToClass(SharedVideo v) async {
    final did = v.draftId, sid = v.sessionId;
    if (did == null || sid == null) {
      showAppNotice('sv_add_no_class'.tr, error: true);
      return;
    }
    final message = 'sv_add_confirm'.tr.replaceAll('{x}', v.sessionName.isEmpty ? 'sv_no_class'.tr : v.sessionName);
    if (!await appConfirm(context, message: message, confirmLabel: 'sv_act_add'.tr)) return;
    if (await _run(v.id, () => _api.addToClass(did, title: v.title.isEmpty ? 'sv_untitled'.tr : v.title, sessionId: sid))) {
      setState(() => _items = [for (final x in _items) if (x.draftId != did) x]);
      showAppNotice('sv_added'.tr);
    }
  }

  Future<void> _delete(SharedVideo v) async {
    final did = v.draftId;
    if (did == null) return;
    if (!await appConfirm(context, message: 'sv_delete_confirm'.tr, danger: true, confirmLabel: 'sv_act_delete'.tr)) return;
    if (await _run(v.id, () => _api.deleteSharedDraft(did))) {
      setState(() => _items = [for (final x in _items) if (x.draftId != did) x]);
      showAppNotice('sv_deleted'.tr);
    }
  }

  Future<void> _more(SharedVideo v) async {
    final a = await showAppSheet<SharedVideoAction>(
      context,
      (sheet) => T2Scope(
        child: ClSheet(
          title: v.title.isEmpty ? 'sv_untitled'.tr : v.title,
          subtitle: v.sessionName.isEmpty ? null : v.sessionName,
          icon: Icons.more_horiz_rounded,
          fill: false,
          footer: const [],
          children: [
            SharedVideoActionsBody(video: v, codeOn: guestCodeOn, onAction: (a) => Navigator.of(sheet).pop(a)),
          ],
        ),
      ),
    );
    if (a == null || !mounted) return;
    switch (a) {
      case SharedVideoAction.expiry:
        await _expiry(v);
      case SharedVideoAction.code:
        await _code(v);
      case SharedVideoAction.addToClass:
        await _addToClass(v);
      case SharedVideoAction.revoke:
        await _revoke(v);
      case SharedVideoAction.deleteVideo:
        await _delete(v);
    }
  }

  List<Widget> _body(DateTime now) {
    if (_loading) return const [AppCard(child: AppListSkeleton(items: 3, padding: EdgeInsets.zero))];
    if (_error != null && _items.isEmpty) {
      return [AppCard(child: AppErrorState(message: _error, onRetry: _load))];
    }
    if (_items.isEmpty) {
      return [
        AppCard(
          key: const ValueKey('sv.empty'),
          child: AppEmpty(icon: Icons.ios_share_rounded, title: 'sv_empty_title'.tr, message: 'sv_empty_line'.tr),
        ),
      ];
    }
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final v in _items)
        if (_filter.keeps(v) && (q.isEmpty || v.title.toLowerCase().contains(q) || v.sessionName.toLowerCase().contains(q))) v,
    ];
    final share = !kIsWeb && !AppConfig.disableList.contains(kShareLinksKey);
    return [
      if (_items.length > SharedVideosPage.searchFrom)
        AppSearchField(key: const ValueKey('sv.search'), hint: 'sv_search'.tr, onChanged: (s) => setState(() => _query = s)),
      SharedVideosFilters(
        filter: _filter,
        counts: {for (final f in SharedVideoFilter.values) f: _items.where(f.keeps).length},
        onFilter: (f) => setState(() => _filter = f),
      ),
      if (shown.isEmpty)
        AppCard(
          key: const ValueKey('sv.none_match'),
          child: AppEmpty(icon: Icons.filter_alt_off_rounded, title: 'sv_none_match'.tr, message: 'sv_none_match_line'.tr),
        )
      else
        SharedVideosGrid(children: [
          for (final v in shown)
            SharedVideoCard(
              video: v,
              now: now,
              busy: _busy.contains(v.id),
              onCopy: () => _copy(v),
              onShare: share ? () => _share(v) : null,
              onMore: () => _more(v),
              onRenew: () => _expiry(v),
            ),
        ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final now = AppTime.now();
    return T2HeroPage(
      title: widget.courseName.trim().isEmpty ? 'sv_title'.tr : widget.courseName.trim(), // the hero carries the title
      pageKey: const ValueKey(kSharedVideosFeatureKey),
      onRefresh: _load,
      width: AppWidth.content,
      hero: SharedVideosHero(courseName: widget.courseName, items: _items, now: now),
      children: _body(now),
    );
  }
}

/// The expiry sheet: the four choices counted from now, Save; an expired link reads "Renew the link". Resolves the
/// updated link, or null when closed or refused.
Future<SharedVideo?> showSharedVideoExpirySheet(BuildContext context, {required SharedVideo video, required SharedVideosApi api}) =>
    showAppSheet<SharedVideo>(context, (_) => SharedVideoExpirySheet(video: video, api: api));

class SharedVideoExpirySheet extends StatefulWidget {
  const SharedVideoExpirySheet({super.key, required this.video, required this.api});

  final SharedVideo video;
  final SharedVideosApi api;

  @override
  State<SharedVideoExpirySheet> createState() => _SharedVideoExpirySheetState();
}

class _SharedVideoExpirySheetState extends State<SharedVideoExpirySheet> {
  int? _days = 7;
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final r = await widget.api.setExpiry(widget.video.id, _days);
      if (!mounted) return;
      showAppNotice('sv_expiry_saved'.tr);
      Navigator.of(context).pop(r);
    } catch (e) {
      showAppNotice(sharedVideoErrorText(e), error: true);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.video;
    return T2Scope(
      child: ClSheet(
        title: v.expired ? 'sv_renew'.tr : 'sv_expiry_title'.tr,
        subtitle: v.title.isEmpty ? null : v.title,
        icon: Icons.timer_outlined,
        fill: false,
        busy: _busy,
        footer: [
          AppButton.primary(
            key: const ValueKey('sv.expiry.save'),
            label: v.expired ? 'sv_renew'.tr : 'sv_save'.tr,
            icon: Icons.check_rounded,
            expand: true,
            busy: _busy,
            onPressed: _busy ? null : _save,
          ),
        ],
        children: [
          SharedVideoExpiryBody(video: v, days: _days, now: AppTime.now(), busy: _busy, onDays: (d) => setState(() => _days = d)),
        ],
      ),
    );
  }
}

/// The access-code sheet. [onChanged] gets every updated link (the page's row follows at once); the plain code lives
/// only in this sheet's state and is gone when it closes.
Future<void> showSharedVideoCodeSheet(BuildContext context,
        {required SharedVideo video, required SharedVideosApi api, ValueChanged<SharedVideo>? onChanged}) =>
    showAppSheet<void>(context, (_) => SharedVideoCodeSheet(video: video, api: api, onChanged: onChanged));

class SharedVideoCodeSheet extends StatefulWidget {
  const SharedVideoCodeSheet({super.key, required this.video, required this.api, this.onChanged});

  final SharedVideo video;
  final SharedVideosApi api;
  final ValueChanged<SharedVideo>? onChanged;

  @override
  State<SharedVideoCodeSheet> createState() => _SharedVideoCodeSheetState();
}

class _SharedVideoCodeSheetState extends State<SharedVideoCodeSheet> {
  late SharedVideo _video = widget.video;
  late SharedCodeStage _stage = widget.video.hasCode ? SharedCodeStage.coded : SharedCodeStage.set;
  final _typed = TextEditingController();
  String? _code, _error;
  bool _busy = false, _changing = false;

  @override
  void dispose() {
    _typed.dispose();
    _code = null;
    super.dispose();
  }

  Future<void> _set({String? code}) async {
    if (code != null) {
      final c = code.trim();
      if (c.length < kGuestCodeMin || c.length > kGuestCodeMax) {
        setState(() => _error = sharedVideoCodeRule('sv_err_bad_code_format'));
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final (v, plain) = await widget.api.setCode(_video.id, code: code);
      if (!mounted) return;
      _typed.clear();
      setState(() {
        _video = v;
        _code = plain;
        _stage = SharedCodeStage.shown;
        _busy = false;
      });
      widget.onChanged?.call(v);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = sharedVideoErrorText(e);
      });
    }
  }

  Future<void> _change() async {
    if (!await appConfirm(context, message: 'sv_code_change_confirm'.tr, danger: true, confirmLabel: 'sv_code_change'.tr)) return;
    if (!mounted) return;
    setState(() {
      _stage = SharedCodeStage.set;
      _changing = true;
      _error = null;
    });
  }

  Future<void> _remove() async {
    if (!await appConfirm(context, message: 'sv_code_remove_confirm'.tr, danger: true, confirmLabel: 'sv_code_remove'.tr)) return;
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final v = await widget.api.removeCode(_video.id);
      widget.onChanged?.call(v);
      if (!mounted) return;
      showAppNotice('sv_code_removed'.tr);
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = sharedVideoErrorText(e);
      });
    }
  }

  Future<void> _copyBoth() async {
    final title = _video.title.isEmpty ? 'sv_untitled'.tr : _video.title;
    await Clipboard.setData(ClipboardData(text: '$title\n${_video.link}\n${'sv_code_field'.tr}: ${_code ?? ''}'));
    showAppNotice('sv_copied_both'.tr);
  }

  @override
  Widget build(BuildContext context) {
    final shown = _stage == SharedCodeStage.shown;
    return T2Scope(
      child: ClSheet(
        title: 'sv_code_title'.tr,
        subtitle: _video.title.isEmpty ? null : _video.title,
        icon: Icons.lock_rounded,
        fill: false,
        busy: _busy,
        footer: shown
            ? [AppButton.secondary(key: const ValueKey('sv.code.done'), label: 'sv_done'.tr, expand: true, onPressed: () => Navigator.of(context).pop())]
            : const [],
        children: [
          SharedVideoCodeBody(
            video: _video,
            stage: _stage,
            controller: _typed,
            code: _code,
            codeOn: guestCodeOn,
            changing: _changing,
            busy: _busy,
            errorText: _error,
            onGenerate: guestCodeOn ? () => _set() : null,
            onSaveTyped: guestCodeOn ? () => _set(code: _typed.text) : null,
            onCopyBoth: _copyBoth,
            onChange: _change,
            onRemove: _remove,
          ),
        ],
      ),
    );
  }
}
