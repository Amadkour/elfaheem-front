// lib/features/admin/app_releases/app_release_detail.dart
//
// One release (D-143): the progress bar and the build server's current step, the live log tail, the artifacts with
// their download (the AAB goes to the Play Console by hand in phase 1), the actions — Cancel (until the upload),
// Retry (failed / canceled), Make live (ready; password), Rollback (the live one; password) — and the facts: branch,
// commit, gate, source, policy, who created it, the dates (AppTime).
//
// Live: `app_release_updated {id, status, progress, step, …}` through EventOrPoll (event_wait.dart). The event's fields
// are drawn at once; while the status stays the same only the new log lines are fetched (GET …/log?after=<last>),
// a new status reloads the whole release. Without the stream: a poll every 3 s while it builds, every minute after.
// [ReleaseDetailView] draws plain values (test/ui/app_releases_layout_test.dart).
//
// D-144 (Codemagic): the channel (store | website) and the per-version settings (workflow, Play track, package name),
// a link to the Codemagic build, the files the website channel uploaded (with their sizes), and for a store version the
// note that Play production / the App Store still review it ("Live" = submitted).
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/core/share/external_link.dart';

import '../../../config/app_config.dart';
import '../../../config/theme/theme_config_provider.dart';
import '../../../core/display/app_fonts.dart';
import '../../../core/live/event_wait.dart';
import '../../../design/app_kit.dart';
import '../../../design/app_notice.dart';
import '../../../design/app_tokens.dart';
import '../../../utils/live_events.dart';
import '../../../utils/widget/base_page.dart';
import '../admin_common.dart' show t;
import '../admin_money_p8.dart' show p8SaveBytes;
import 'app_release_form.dart' show ReleasePasswordPrompt, askReleasePassword;
import 'app_releases_api.dart';
import 'app_releases_models.dart';
import 'app_releases_text.dart';
import 'app_releases_view.dart';
import '../sup/sup_kit.dart';
import '../sup/sup_parts_e.dart';

/// Saves a downloaded artifact (tests pass their own).
typedef ReleaseFileSaver = Future<void> Function(Uint8List bytes, String name);

Future<void> _saveFile(Uint8List bytes, String name) => p8SaveBytes(bytes, name);

/// Opens a link outside the app (the Codemagic build page, a published file).
Future<void> openReleaseLink(String url) async {
  await openExternalLink(url, failText: t('تعذّر فتح الرابط', 'Could not open the link'));
}

/// True when [e] is about release [id] (`id` or `release_id`).
bool releaseEventMatches(LiveEvent e, int id) =>
    (e.type == LiveEvents.appReleaseUpdated || e.type == LiveEvents.appReleaseLive) &&
    ('${e.data['id'] ?? ''}' == '$id' || '${e.data['release_id'] ?? ''}' == '$id');

class AppReleaseDetailPage extends StatefulWidget {
  const AppReleaseDetailPage({
    super.key,
    required this.id,
    this.initial,
    this.api = const AppReleasesApi(),
    this.stream,
    this.bus,
    this.askPassword = askReleasePassword,
    this.saveFile = _saveFile,
    this.codemagicAppId,
    this.openLink = openReleaseLink,
  });

  final int id;

  /// The Codemagic application id (from `GET …/config`), for the build link when the release carries none.
  final String? codemagicAppId;
  final ValueChanged<String> openLink;

  /// Drawn at once while the full release (with its log) loads.
  final AppRelease? initial;
  final AppReleasesApi api;
  final LiveStreamHandle? stream;
  final LiveEvents? bus;
  final ReleasePasswordPrompt askPassword;
  final ReleaseFileSaver saveFile;

  @override
  State<AppReleaseDetailPage> createState() => AppReleaseDetailPageState();
}

class AppReleaseDetailPageState extends State<AppReleaseDetailPage> {
  late AppRelease? _r = widget.initial;
  String? _error;
  String? _busy;
  EventOrPoll? _poller;
  bool? _pollActive;

  /// The last trigger was an event that left the status as it was: only the new log lines are fetched.
  bool _logOnly = false;

  AppReleasesApi get _api => widget.api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _poller?.dispose();
    super.dispose();
  }

  void _syncPoller() {
    final active = _r?.active ?? true;
    if (_pollActive == active && _poller != null) return;
    _pollActive = active;
    _poller?.dispose();
    _poller = EventOrPoll(
      poll: _tick,
      every: active ? const Duration(seconds: 3) : const Duration(minutes: 1),
      fallbackEvery: active ? const Duration(seconds: 20) : const Duration(minutes: 5),
      names: const {LiveEvents.appReleaseUpdated, LiveEvents.appReleaseLive},
      match: (e) => releaseEventMatches(e, widget.id),
      onEvent: _onEvent,
      bus: widget.bus,
      stream: widget.stream,
    )..start();
  }

  void _onEvent(LiveEvent e) {
    final r = _r;
    if (r == null || !mounted) return;
    final next = r.withEvent(e.data);
    _logOnly = next.status == r.status && e.type == LiveEvents.appReleaseUpdated;
    setState(() => _r = next);
  }

  Future<void> _tick() async {
    final logOnly = _logOnly;
    _logOnly = false;
    final r = _r;
    if (logOnly && r != null) {
      try {
        final more = await _api.log(widget.id, after: r.log.isEmpty ? 0 : r.log.last.n);
        if (mounted && more.isNotEmpty) setState(() => _r = _r?.withLog(more));
      } catch (_) {/* the next tick tries again */}
      return;
    }
    await _load(silent: true);
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final r = await _api.get(widget.id);
      if (!mounted) return;
      setState(() {
        _r = r;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (!silent || _r == null) setState(() => _error = ReleaseFailure.from(e).message);
    }
    if (mounted) _syncPoller();
  }

  Future<void> _run(String what, Future<AppRelease?> Function() call, String done) async {
    if (_busy != null) return;
    setState(() => _busy = what);
    try {
      final r = await call();
      if (!mounted) return;
      if (r != null) setState(() => _r = r);
      showAppNotice(done);
    } catch (e) {
      if (mounted) showAppNotice(ReleaseFailure.from(e).message, error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
    await _load(silent: true);
  }

  Future<void> _cancel() async {
    final ok = await appConfirm(context,
        danger: true,
        confirmLabel: t('إلغاء البناء', 'Cancel the build'),
        message: t('إلغاء بناء ${_r!.label}؟ يتوقف خادم البناء ولا يُنشر شيء.', 'Cancel the build of ${_r!.label}? The build server stops and nothing is published.'));
    if (!ok) return;
    await _run('cancel', () => _api.cancel(widget.id), t('أُلغي البناء', 'Build canceled'));
  }

  Future<void> _retry() => _run('retry', () => _api.retry(widget.id), t('أُعيد البناء إلى الطابور', 'The build is queued again'));

  /// The reference's sheets carry the password field; a test's own prompt keeps the two steps.
  bool get _ownSheets => identical(widget.askPassword, askReleasePassword);

  Future<void> _publish() async {
    final r = _r!;
    if (_ownSheets) {
      final pw = await showSupConfirm(context,
          icon: Icons.rocket_launch_rounded,
          title: t('تنشر ${releasePlatformShort(r.platform)} ${r.label} الحين؟', 'Make ${releasePlatformShort(r.platform)} ${r.label} live now?'),
          message: t('البناء والنشر يحتاجون كلمة مرورك، حتى لو كنت داخل.', 'Building and publishing need your password, even when signed in.'),
          consequences: [SupConseq('${releasePolicyHint(r.policy)}.', tone: AppTone.info)],
          password: true,
          confirmLabel: t('انشره الحين', 'Make live'));
      if (pw == null || !mounted) return;
      await _run('publish', () => _api.publish(widget.id, password: pw), t('${r.label} منشور الآن', '${r.label} is live now'));
      return;
    }
    final ok = await appConfirm(context,
        confirmLabel: t('انشره الآن', 'Make live'),
        message: t('نشر ${releasePlatformShort(r.platform)} ${r.label} الآن؟ ${releasePolicyHint(r.policy)}.',
            'Make ${releasePlatformShort(r.platform)} ${r.label} live now? ${releasePolicyHint(r.policy)}.'));
    if (!ok || !mounted) return;
    final pw = await widget.askPassword(context);
    if (pw == null || pw.isEmpty) return;
    await _run('publish', () => _api.publish(widget.id, password: pw), t('${r.label} منشور الآن', '${r.label} is live now'));
  }

  Future<void> _rollback() async {
    final r = _r!;
    if (_ownSheets) {
      final name = releasePlatformShort(r.platform);
      final pw = await showSupConfirm(context,
          icon: Icons.undo_rounded,
          danger: true,
          title: t('ترجع $name عن ${r.label}؟', 'Roll $name back from ${r.label}?'),
          message: t('الإصدار ${r.label} ينسحب من «الأحدث»، ويرجع الإصدار المنشور اللي قبله.',
              '${r.label} leaves “latest”, and the live version before it comes back.'),
          consequences: [
            SupConseq(t('اللي حدّثوا لـ ${r.version} يبقون عليه، الرجوع ما يحذف التطبيق من أجهزتهم',
                'Whoever updated to ${r.version} keeps it; a rollback removes nothing from their devices'), tone: AppTone.info),
            SupConseq(t('رسالة التحديث ترجع تشير للإصدار السابق', 'The update prompt points at the previous version again'), tone: AppTone.info),
          ],
          password: true,
          passwordFirst: false,
          confirmLabel: t('رجوع للسابق', 'Roll back'));
      if (pw == null || !mounted) return;
      await _run('rollback', () => _api.rollback(widget.id, password: pw), t('عاد الإصدار السابق', 'The previous version is live again'));
      return;
    }
    final ok = await appConfirm(context,
        danger: true,
        confirmLabel: t('ارجع للسابق', 'Roll back'),
        message: t('الرجوع عن ${r.label}؟ يعود الإصدار المنشور السابق لـ${releasePlatformShort(r.platform)}.',
            'Roll back ${r.label}? The previous live version of ${releasePlatformShort(r.platform)} goes live again.'));
    if (!ok || !mounted) return;
    final pw = await widget.askPassword(context);
    if (pw == null || pw.isEmpty) return;
    await _run('rollback', () => _api.rollback(widget.id, password: pw), t('عاد الإصدار السابق', 'The previous version is live again'));
  }

  Future<void> _download(ReleaseArtifact a) async {
    if (_busy != null) return;
    // a website-channel file is already public (GET /app/downloads/<platform>/<name>): the browser downloads it
    if (a.url != null && a.url!.startsWith('https://')) {
      widget.openLink(a.url!);
      return;
    }
    setState(() => _busy = 'artifact:${a.name}');
    try {
      final bytes = await _api.artifact(widget.id, a.name);
      await widget.saveFile(bytes, a.name);
    } catch (e) {
      if (mounted) showAppNotice(ReleaseFailure.from(e).message, error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    final name = r == null ? t('الإصدار', 'Version') : '${releasePlatformShort(r.platform)} ${r.label}';
    SupHeroButton hero(String key, String label, IconData icon, VoidCallback onTap) => SupHeroButton(
        key: ValueKey('release.action.$key'), label: label, icon: icon, busy: _busy == key, onTap: _busy == null ? onTap : null);
    return BasePage(
      key: const ValueKey('admin.app_releases'),
      child: SupPage(
        title: t('تفاصيل البناء', 'Build details'),
        kicker: r == null ? 'a2_rel_kicker'.tr : t('بناء ${r.label}', 'Build ${r.label}'),
        headline: r == null ? name : releaseHeadline(r),
        line: r != null && r.active ? t('تقدر تطلع من الصفحة، والحالة تتحدّث هنا لحالها.', 'You can leave this page; the status updates here by itself.') : null,
        onRefresh: _load,
        actions: [
          if (r != null && r.canCancel) hero('cancel', t('إلغاء البناء', 'Cancel the build'), Icons.close_rounded, _cancel),
          if (r != null && r.canRetry) hero('retry', t('أعد المحاولة', 'Retry'), Icons.replay_rounded, _retry),
          if (r != null && r.canRollback) hero('rollback', t('ارجع للإصدار السابق', 'Back to the previous version'), Icons.undo_rounded, _rollback),
        ],
        heroBottom: r == null ? null : ReleaseHeroProgress(release: r),
        body: _error != null && r == null
            ? AppEmpty(icon: Icons.cloud_off_rounded, title: _error!, actionLabel: t('إعادة المحاولة', 'Retry'), onAction: _load)
            : r == null
                ? const AppListSkeleton(items: 4, withAvatar: false)
                : ReleaseDetailView(
                    release: r,
                    busy: _busy,
                    onCancel: r.canCancel ? _cancel : null,
                    onRetry: r.canRetry ? _retry : null,
                    onPublish: r.canPublish ? _publish : null,
                    onRollback: r.canRollback ? _rollback : null,
                    onDownload: _download,
                    codemagicLink: r.codemagicLink(appId: widget.codemagicAppId),
                    onOpenLink: widget.openLink,
                  ),
      ),
    );
  }
}

/// The hero's one sentence about a release.
String releaseHeadline(AppRelease r) {
  final p = releasePlatformShort(r.platform);
  return switch (r.shownStatus) {
    'queued' => t('$p بانتظار دوره في البناء', '$p is waiting for its build'),
    'testing' => t('يختبر $p الحين', 'Testing $p now'),
    'building' => t('يبني $p الحين', 'Building $p now'),
    'uploading' => t('يرفع $p الحين', 'Uploading $p now'),
    'ready' => t('$p ${r.label} جاهز للنشر', '$p ${r.label} is ready to go live'),
    'live' => t('$p ${r.label} منشور', '$p ${r.label} is live'),
    'failed' => t('فشل بناء $p', 'The $p build failed'),
    'canceled' => t('أُلغي بناء $p', 'The $p build was canceled'),
    _ => '$p · ${releaseStatusName(r.shownStatus)}',
  };
}

/// What the release does now: the server's step, else the newest log line while it builds, else its state.
String? releaseStepText(AppRelease r) =>
    r.step ??
    (r.active && r.log.isNotEmpty ? r.log.last.text : null) ??
    switch (r.status) {
      'queued' => r.viaRunner
          ? t('ينتظر مشغّل البناء على حاسوبك', 'Waiting for the build runner on your computer')
          : (r.viaCodemagic ? t('في طابور Codemagic', 'Waiting in the Codemagic queue') : t('ينتظر خادم البناء', 'Waiting for the build server')),
      'building' || 'testing' || 'uploading' => releaseStatusName(r.status),
      'ready' => r.autoPublish && (r.viaCodemagic || r.source != 'google_play') ? t('يُنشر الآن', 'Publishing') : t('جاهز — اضغط «انشره الآن»', 'Ready — press Make live'),
      'live' when !r.current => t('استبدله إصدار أحدث', 'A newer version replaced it'),
      'live' => r.liveAt == null ? t('منشور', 'Live') : t('منشور منذ ${AppTime.dateTime(r.liveAt!)}', 'Live since ${AppTime.dateTime(r.liveAt!)}'),
      _ => null,
    };

/// The hero's progress: the step on the start side, the percentage at the end, the bar under them.
class ReleaseHeroProgress extends StatelessWidget {
  const ReleaseHeroProgress({super.key, required this.release});

  final AppRelease release;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = release;
    final step = releaseStepText(r);
    final pct = r.progress?.round();
    final bar = r.active || r.status == 'ready' || r.progress != null;
    if (step == null && !bar) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
          child: Text(step ?? '',
              key: const ValueKey('release.step'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
        ),
        if (pct != null)
          Text('$pct%',
              textDirection: TextDirection.ltr,
              style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
      ]),
      if (bar) ...[
        const SizedBox(height: AppSpace.xs),
        AppProgressBar(
          key: const ValueKey('release.progress'),
          value: r.status == 'live' || r.status == 'ready' ? 100 : (r.progress ?? 0),
          color: c.accent2,
          height: AppSpace.xs,
        ),
      ],
    ]);
  }
}

/// The release drawn from plain values.
class ReleaseDetailView extends StatelessWidget {
  const ReleaseDetailView({
    super.key,
    required this.release,
    this.busy,
    this.onCancel,
    this.onRetry,
    this.onPublish,
    this.onRollback,
    this.onDownload,
    this.codemagicLink,
    this.onOpenLink,
  });

  final AppRelease release;

  /// The Codemagic build page of this release (D-144), when known.
  final String? codemagicLink;
  final ValueChanged<String>? onOpenLink;

  /// The action running now: 'cancel', 'publish', 'artifact:' + the file name, …
  final String? busy;
  final VoidCallback? onCancel, onRetry, onPublish, onRollback;
  final ValueChanged<ReleaseArtifact>? onDownload;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: SupPage.bodyPadding(context), children: [
      SupSplit(
        main: [
          if (release.builds) ReleaseLogCard(lines: release.log, running: release.active, codemagic: release.viaCodemagic, runner: release.viaRunner),
          if (release.artifacts.isNotEmpty) _Artifacts(release: release, busy: busy, onDownload: onDownload),
          _Header(release: release, codemagicLink: codemagicLink, onOpenLink: onOpenLink),
        ],
        side: [
          if (release.builds) ReleaseStepsCard(release: release),
          _Facts(release: release, busy: busy, onPublish: onPublish),
          _Notes(release: release),
        ],
      ),
    ]);
  }
}

/// The build's steps from its status: done, now, waiting (the reference's `.su-steps`).
class ReleaseStepsCard extends StatelessWidget {
  const ReleaseStepsCard({super.key, required this.release});

  final AppRelease release;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = release;
    final steps = <(String, String)>[
      ('queued', t('تجهيز', 'Preparing')),
      if (r.gate == 'test_first') ('testing', t('الاختبارات', 'Tests')),
      ('building', t('بناء ${releasePlatformShort(r.platform)}', 'Build ${releasePlatformShort(r.platform)}')),
      ('uploading', t('التوقيع والرفع', 'Signing and upload')),
      ('ready', t('جاهز للنشر', 'Ready')),
      ('live', t('النشر', 'Going live')),
    ];
    final order = [for (final s in steps) s.$1];
    final finished = r.status == 'live' || r.status == 'rolled_back';
    final at = finished ? order.length : order.indexOf(r.status);
    final stopped = r.status == 'failed' || r.status == 'canceled';
    final ok = appKitTone(context, AppTone.success), now = appKitTone(context, AppTone.warning);
    return SupBox(
      title: t('الخطوات', 'Steps'),
      trailing: stopped ? AppStatusBadge(label: releaseStatusName(r.status), tone: AppTone.danger, dense: true) : null,
      children: [
        for (var i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Column(children: [
                Container(
                  width: AppIconSize.xl,
                  height: AppIconSize.xl,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < at ? ok.color : (i == at ? now.tint : c.inputBg),
                    border: Border.all(color: i == at ? now.color : c.divider, width: i == at ? AppBorder.focus : AppBorder.hairline),
                  ),
                  child: Text('${i + 1}',
                      style: AppType.label(context).copyWith(
                          fontWeight: FontWeight.w700, color: i < at ? c.onHero : (i == at ? now.ink : c.textMedium))),
                ),
                if (i < steps.length - 1)
                  Expanded(child: Container(width: AppBorder.focus, color: i < at ? ok.color : c.divider)),
              ]),
              AppSpace.gapSm,
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.sm),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(steps[i].$2, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark)),
                    Text(
                      i < at
                          ? t('تم', 'Done')
                          : i == at
                              ? (r.progress != null && r.active ? t('الحين، ${r.progress!.round()}٪', 'Now, ${r.progress!.round()}%') : t('الحين', 'Now'))
                              : (steps[i].$1 == 'live' && !r.autoPublish ? t('ينتظر قرارك', 'Waits for you') : t('ينتظر', 'Waiting')),
                      style: AppType.meta(context),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.release, this.codemagicLink, this.onOpenLink});

  final AppRelease release;
  final String? codemagicLink;
  final ValueChanged<String>? onOpenLink;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = release;
    return SupBox(
      key: const ValueKey('release.header'),
      title: t('الحالة', 'Status'),
      icon: releasePlatformIcon(r.platform),
      children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
          releaseChipOf(r),
          if (r.isLive && r.status != 'live') AppBadgePill(t('منشور', 'Live'), color: c.success, icon: Icons.check_circle_rounded),
          AppBadgePill(releasePolicyName(r.policy), color: r.policy == 'must' ? c.danger : c.textMedium),
          AppBadgePill(releaseChannelName(r.platform, r.channel), color: c.textMedium, icon: releaseChannelIcon(r.platform, r.channel)),
        ]),
        if (r.status == 'failed' && r.error != null) ...[
          const SizedBox(height: AppSpace.sm),
          AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: releaseErrorText(r.error, r.error!)),
        ],
        if (r.isStore && r.viaCodemagic && r.status != 'failed' && r.status != 'canceled') ...[
          const SizedBox(height: AppSpace.sm),
          AppBanner(key: const ValueKey('release.store_note'), icon: Icons.gavel_rounded, color: c.warning, text: releaseStoreReviewNote(r.platform)),
        ],
        if (!r.viaCodemagic && r.source == 'google_play' && r.platform == 'android' && (r.status == 'ready' || r.status == 'live')) ...[
          const SizedBox(height: AppSpace.sm),
          AppBanner(
            icon: Icons.back_hand_outlined,
            color: c.warning,
            text: t('نزّل ملف AAB من الملفات وارفعه في Play Console، ثم اضغط «انشره الآن».',
                'Download the AAB from the files, upload it in the Play Console, then press Make live.'),
          ),
        ],
        if (codemagicLink != null) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (codemagicLink != null)
              TextButton.icon(
                key: const ValueKey('release.codemagic'),
                onPressed: onOpenLink == null ? null : () => onOpenLink!(codemagicLink!),
                style: TextButton.styleFrom(foregroundColor: c.isDark ? c.primaryLight : c.primary, minimumSize: const Size(48, AppTouch.min)),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(t('البناء على Codemagic', 'The build on Codemagic'),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: AppFonts.family, fontWeight: FontWeight.w600)),
              ),
          ]),
        ],
      ],
    );
  }
}

/// The build server's log, newest at the bottom; it follows new lines while the reader is at the bottom.
class ReleaseLogCard extends StatefulWidget {
  const ReleaseLogCard({super.key, required this.lines, this.running = false, this.codemagic = false, this.runner = false});

  final List<ReleaseLogLine> lines;
  final bool running;

  /// Built on Codemagic: the steps arrive from its status sync (the full log is on the build's page).
  final bool codemagic;

  /// Built by your own runner (D-146): its full log arrives here.
  final bool runner;

  @override
  State<ReleaseLogCard> createState() => _ReleaseLogCardState();
}

class _ReleaseLogCardState extends State<ReleaseLogCard> {
  final _scroll = ScrollController();
  bool _follow = true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final p = _scroll.position;
      _follow = p.pixels >= p.maxScrollExtent - 24;
    });
    _toBottom();
  }

  @override
  void didUpdateWidget(covariant ReleaseLogCard old) {
    super.didUpdateWidget(old);
    final grew = widget.lines.isNotEmpty && (old.lines.isEmpty || widget.lines.last.n != old.lines.last.n);
    if (grew && _follow) _toBottom();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lines = widget.lines;
    final style = AppType.meta(context).copyWith(color: c.textDark, height: 1.45).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return AppCard(
      key: const ValueKey('release.log'),
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.receipt_long_rounded, size: 20, color: c.textMedium),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(t('سجل البناء', 'Build log'), style: AppType.section(context).copyWith(fontFamily: AppFonts.family))),
          if (widget.running)
            AppBadgePill(t('مباشر', 'Live tail'), color: c.success, icon: Icons.fiber_manual_record_rounded),
          IconButton(
            tooltip: t('نسخ السجل', 'Copy the log'),
            onPressed: lines.isEmpty
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: lines.map((l) => l.text).join('\n')));
                    showAppNotice(t('نُسخ السجل', 'Log copied'));
                  },
            icon: const Icon(Icons.copy_rounded, size: 20),
          ),
        ]),
        const SizedBox(height: AppSpace.xs),
        Container(
          height: 340,
          decoration: BoxDecoration(color: c.inputBg, borderRadius: AppRadius.chipAll),
          child: lines.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.md),
                    child: Text(
                        widget.running
                            ? (widget.runner
                                ? t('ينتظر أول سطر من مشغّل البناء…', 'Waiting for the first line from the build runner…')
                                : (widget.codemagic ? t('ينتظر أول خطوة من Codemagic…', 'Waiting for the first step from Codemagic…') : t('ينتظر أول سطر من خادم البناء…', 'Waiting for the first line from the build server…')))
                            : t('لا سجل', 'No log'),
                        textAlign: TextAlign.center, style: AppType.meta(context).copyWith(fontFamily: AppFonts.family)),
                  ),
                )
              : Directionality(
                  textDirection: TextDirection.ltr,
                  child: SelectionArea(
                    child: Scrollbar(
                      controller: _scroll,
                      child: ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(AppSpace.xs),
                        itemCount: lines.length,
                        itemBuilder: (_, i) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SizedBox(
                            width: 44,
                            child: Text('${lines[i].n}', style: style.copyWith(color: c.textLight), textAlign: TextAlign.end),
                          ),
                          const SizedBox(width: AppSpace.xs),
                          Expanded(child: Text(lines[i].text, style: style)),
                        ]),
                      ),
                    ),
                  ),
                ),
        ),
      ]),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts({required this.release, this.busy, this.onPublish});

  final AppRelease release;
  final String? busy;
  final VoidCallback? onPublish;

  @override
  Widget build(BuildContext context) {
    final r = release;
    final rows = <(IconData, String, String, bool)>[
      (releaseChannelIcon(r.platform, r.channel), t('قناة التنزيل', 'Download channel'), releaseChannelName(r.platform, r.channel), false),
      if (r.builds) ...[
        (Icons.account_tree_outlined, t('الفرع', 'Branch'), r.branch ?? '—', true),
        if (r.workflow != null) (Icons.route_rounded, t('سير العمل', 'Workflow'), r.workflow!, true),
        if (r.track != null) (Icons.alt_route_rounded, t('مسار Google Play', 'Play track'), r.track!, true),
        if (r.packageName != null) (Icons.inventory_2_outlined, t('اسم الحزمة', 'Package name'), r.packageName!, true),
        (Icons.commit_rounded, t('الإيداع', 'Commit'), r.shortCommit ?? t('يُحدَّد عند بدء البناء', 'Pinned when the build starts'), r.shortCommit != null),
        (Icons.fact_check_outlined, t('الفحص', 'Gate'), releaseGateName(r.gate), false),
      ],
      if (r.storeUrl != null) (Icons.link_rounded, t('الرابط', 'Link'), r.storeUrl!, true),
      if (r.downloadUrl != null && r.downloadUrl != r.storeUrl) (Icons.download_outlined, t('رابط التحديث', 'Update link'), r.downloadUrl!, true),
      if ((r.attempt ?? 1) > 1) (Icons.replay_rounded, t('المحاولة', 'Attempt'), '${r.attempt}', false),
      (Icons.system_update_rounded, t('سياسة التحديث', 'Update policy'), releasePolicyName(r.policy), false),
      if (r.minSupported != null) (Icons.low_priority_rounded, t('أقل إصدار مدعوم', 'Minimum supported'), r.minSupported!, true),
      (Icons.rocket_launch_outlined, t('النشر التلقائي', 'Auto publish'), r.autoPublish ? t('نعم', 'Yes') : t('لا', 'No'), false),
      if (r.createdBy != null) (Icons.person_outline_rounded, t('أنشأه', 'Created by'), r.createdBy!, false),
      if (r.createdAt != null) (Icons.event_outlined, t('أُنشئ', 'Created'), AppTime.dateTime(r.createdAt!), false),
      if (r.startedAt != null) (Icons.play_circle_outline_rounded, t('بدأ', 'Started'), AppTime.dateTime(r.startedAt!), false),
      if (r.finishedAt != null) (Icons.flag_outlined, t('انتهى', 'Finished'), AppTime.dateTime(r.finishedAt!), false),
      if (r.liveAt != null) (Icons.check_circle_outline_rounded, t('نُشر', 'Went live'), AppTime.dateTime(r.liveAt!), false),
    ];
    return AppCard(
      key: const ValueKey('release.facts'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('تفاصيل', 'Details'), style: AppType.section(context).copyWith(fontFamily: AppFonts.family)),
        const SizedBox(height: AppSpace.xs),
        for (final (icon, label, value, ltr) in rows) _FactRow(icon: icon, label: label, value: value, ltr: ltr),
        if (onPublish != null) ...[
          const SizedBox(height: AppSpace.sm),
          AppButton.primary(
            key: const ValueKey('release.action.publish'),
            icon: Icons.rocket_launch_rounded,
            label: t('انشره الحين', 'Make live'),
            busy: busy == 'publish',
            expand: true,
            onPressed: busy == null ? onPublish : null,
          ),
        ],
      ]),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.icon, required this.label, required this.value, this.ltr = false});

  final IconData icon;
  final String label, value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: AppIconSize.sm, color: c.textLight),
        const SizedBox(width: AppSpace.xs),
        Expanded(flex: 2, child: Text(label, style: AppType.meta(context).copyWith(fontFamily: AppFonts.family))),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          flex: 3,
          // a branch / commit / link stays left-to-right, still at the row's end
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(value,
                textDirection: ltr ? TextDirection.ltr : null,
                textAlign: ltr ? TextAlign.left : TextAlign.end,
                style: AppType.row(context).copyWith(fontFamily: AppFonts.family)),
          ),
        ),
      ]),
    );
  }
}

class _Artifacts extends StatelessWidget {
  const _Artifacts({required this.release, this.busy, this.onDownload});

  final AppRelease release;
  final String? busy;
  final ValueChanged<ReleaseArtifact>? onDownload;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('release.artifacts'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(release.channel == 'website' && (release.viaCodemagic || release.viaRunner) ? t('الملفات على خادمنا', 'Files on our server') : t('الملفات', 'Files'),
            style: AppType.section(context).copyWith(fontFamily: AppFonts.family)),
        const SizedBox(height: AppSpace.xs),
        for (final a in release.artifacts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
            child: Row(children: [
              Icon(
                  switch (a.kind) {
                    'aab' => Icons.shop_rounded,
                    'apk' => Icons.android_rounded,
                    'zip' || 'tar.gz' || 'gz' || 'tar' => Icons.folder_zip_outlined,
                    'deb' => Icons.terminal_rounded,
                    _ => Icons.insert_drive_file_outlined,
                  },
                  size: AppIconSize.md,
                  color: c.textMedium),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.name, textDirection: TextDirection.ltr, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: AppType.row(context).copyWith(fontFamily: AppFonts.family)),
                  if (a.size != null || a.sha256 != null)
                    Text([releaseBytes(a.size), if (a.sha256 != null) 'sha256 ${a.sha256!.substring(0, a.sha256!.length.clamp(0, 12))}…'].where((s) => s.isNotEmpty).join(' · '),
                        textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: AppType.meta(context).copyWith(fontFamily: AppFonts.family)),
                ]),
              ),
              busy == 'artifact:${a.name}'
                  ? const Padding(padding: EdgeInsets.all(AppSpace.sm + AppBorder.focus), child: SizedBox(width: AppIconSize.md, height: AppIconSize.md, child: CircularProgressIndicator(strokeWidth: AppBorder.focus)))
                  : IconButton(
                      key: ValueKey('release.download.${a.name}'),
                      tooltip: t('تنزيل', 'Download'),
                      onPressed: onDownload == null || busy != null ? null : () => onDownload!(a),
                      icon: Icon(Icons.download_rounded, color: c.isDark ? c.primaryLight : c.primary),
                    ),
            ]),
          ),
      ]),
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes({required this.release});

  final AppRelease release;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = release.notesAr.trim(), en = release.notesEn.trim();
    final first = AppConfig.lang == 'ar' ? [(ar, true), (en, false)] : [(en, false), (ar, true)];
    return AppCard(
      key: const ValueKey('release.notes'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('ما الجديد', "What's new"), style: AppType.section(context).copyWith(fontFamily: AppFonts.family)),
        const SizedBox(height: AppSpace.xs),
        if (ar.isEmpty && en.isEmpty)
          Text(t('لا ملاحظات', 'No notes'), style: AppType.meta(context).copyWith(fontFamily: AppFonts.family))
        else
          for (final (text, rtl) in first)
            if (text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Text(text,
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    style: AppType.row(context)
                        .copyWith(fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback, color: c.textMedium, height: 1.5)),
              ),
      ]),
    );
  }
}
