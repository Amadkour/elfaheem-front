// lib/features/admin/app_releases/app_release_form.dart
//
// "New version" (D-143, docs/release/APP_RELEASES.md "Flow" 1) as a full page: the platform as cards, version +
// build number (prefilled from the newest one + 1), what's new in Arabic and English, the update policy + the minimum
// supported version, the branch (default `production`) and the gate for the platforms the build server builds, the
// download source with its link, and "publish when the build succeeds".
// D-144 (docs/release/APP_RELEASES_CODEMAGIC.md): the download channel per platform (store | website, only the valid
// ones), the Codemagic settings prefilled from `GET …/config` defaults and editable (workflow, Play track + package
// name, store link, branch — never a secret), and a readiness box listing what the server still lacks (env names);
// Create stays OFF while the chosen platform + channel is not ready, and a 400 `channel_not_configured` lands there too. Create asks for the account password (the
// re-auth sheet) and sends it with the request; the server's refusals land on their field (version_exists → the
// version, branch_invalid / branch_not_found → the branch) or in the strip above the button (reauth_failed,
// build_running). On success the page pops with the new release.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../config/app_config.dart';
import '../../../config/theme/theme_config_provider.dart';
import '../../../core/display/app_fonts.dart';
import '../../../design/app_kit.dart';
import '../../../design/app_notice.dart';
import '../../../design/app_tokens.dart';
import '../../auth/reauth_sheet.dart';
import '../admin_common.dart' show t;
import 'app_releases_api.dart';
import 'app_releases_models.dart';
import 'app_releases_text.dart';
import 'app_releases_view.dart' show releaseChipOf;
import '../sup/sup_kit.dart';
import '../sup/sup_parts_e.dart';

/// Asks for the account password (the re-auth sheet, without the two-step code field); null when dismissed.
typedef ReleasePasswordPrompt = Future<String?> Function(BuildContext context);

Future<String?> askReleasePassword(BuildContext context) async {
  final r = await showAppSheet<Reauth>(context, (ctx) => ReauthSheetBody(showMfa: false, onSubmit: (r) => Navigator.pop(ctx, r)));
  return r?.password;
}

/// The branch the live site is built from today (shown as a hint under the branch field).
const String kLiveSiteBranch = 'organizations';

class NewAppReleasePage extends StatefulWidget {
  const NewAppReleasePage({
    super.key,
    this.api = const AppReleasesApi(),
    this.latest = const {},
    this.nextBuild = const {},
    this.initialPlatform = 'android',
    this.initialChannel,
    this.askPassword = askReleasePassword,
    this.config,
    this.recent = const [],
    this.onNewToken,
  });

  /// The newest releases of every platform (the side card "Latest releases").
  final List<AppRelease> recent;

  /// A new build server token (the hero's button); null: no button.
  final VoidCallback? onNewToken;

  final AppReleasesApi api;

  /// The newest release of each platform (the version / build number are prefilled from it + 1).
  final Map<String, AppRelease> latest;

  /// The server's default build number per platform (`next_build_number` of the list).
  final Map<String, int> nextBuild;
  final String initialPlatform;

  /// The channel picked at open (the platform's default when null or not offered).
  final String? initialChannel;
  final ReleasePasswordPrompt askPassword;

  /// The Codemagic setup, when the caller has it already (fetched from [api] otherwise).
  final ReleaseConfig? config;

  @override
  State<NewAppReleasePage> createState() => NewAppReleasePageState();
}

class NewAppReleasePageState extends State<NewAppReleasePage> {
  late String _platform = widget.initialPlatform;
  late String _channel = _validChannel(widget.initialPlatform, widget.initialChannel);
  final _version = TextEditingController();
  final _build = TextEditingController();
  final _notesAr = TextEditingController();
  final _notesEn = TextEditingController();
  final _min = TextEditingController();
  final _branch = TextEditingController(text: 'production');
  final _url = TextEditingController();
  final _workflow = TextEditingController();
  final _package = TextEditingController();
  String _track = 'internal';
  String _policy = 'recommended';
  String _gate = 'test_first';

  /// D-146: `runner` (your computer, free) or `codemagic`; the server's default once the config is in.
  String _executor = 'codemagic';
  bool _auto = true;
  bool _busy = false;
  Map<String, String> _errors = const {};

  /// A refusal that belongs to no field (wrong password, a build already running, …).
  String? _general;

  /// The Codemagic setup (`GET …/config`); null while it loads or when it failed ([_configError]).
  late ReleaseConfig? _config = widget.config;
  String? _configError;

  /// What the server listed in a 400 `channel_not_configured`, per `platform:channel` (cleared by a new check).
  final Map<String, ReleaseReadiness> _serverMissing = {};

  static String _validChannel(String platform, String? channel) {
    final offered = releaseChannelsFor(platform);
    return channel != null && offered.contains(channel) ? channel : offered.first;
  }

  @override
  void initState() {
    super.initState();
    _prefill();
    _executor = _defaultExecutor(_config);
    if (_config == null) _loadConfig();
  }

  /// The executor the form starts on: the server's default (runner), Codemagic on an older server.
  static String _defaultExecutor(ReleaseConfig? cfg) {
    if (cfg == null || !cfg.supportsRunner) return 'codemagic';
    return kReleaseExecutors.contains(cfg.defaultExecutor) ? cfg.defaultExecutor! : 'runner';
  }

  /// The executor that builds this channel: your computer cannot upload to a store, so a store channel is Codemagic's.
  String get _effectiveExecutor => _channel == 'store' ? 'codemagic' : _executor;

  @override
  void dispose() {
    for (final c in [_version, _build, _notesAr, _notesEn, _min, _branch, _url, _workflow, _package]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadConfig() async {
    setState(() => _configError = null);
    try {
      final cfg = await widget.api.config();
      if (!mounted) return;
      setState(() {
        _config = cfg;
        _executor = _defaultExecutor(cfg);
        _serverMissing.clear();
        _prefillConfig();
      });
    } catch (e) {
      if (mounted) setState(() => _configError = ReleaseFailure.from(e).message);
    }
  }

  void _prefill() {
    final last = widget.latest[_platform];
    _version.text = last == null ? '1.0.0' : nextPatchVersion(last.version);
    _build.text = '${widget.nextBuild[_platform] ?? (last?.buildNumber ?? 0) + 1}';
    _prefillConfig();
  }

  /// The server's defaults for this platform + channel into the fields (editable).
  void _prefillConfig() {
    final d = _config?.defaultsFor(_platform, _channel);
    _workflow.text = d?.workflow ?? '';
    _package.text = d?.packageName ?? '';
    _url.text = d?.storeUrl ?? '';
    _track = kPlayTracks.contains(d?.track) ? d!.track! : 'internal';
    if (d?.branch != null) _branch.text = d!.branch!;
  }

  void _pickPlatform(String p) {
    if (p == _platform) return;
    setState(() {
      _platform = p;
      _channel = _validChannel(p, _channel);
      _errors = const {};
      _general = null;
      _prefill();
    });
  }

  void _pickChannel(String ch) {
    if (ch == _channel) return;
    setState(() {
      _channel = ch;
      _errors = const {};
      _general = null;
      _prefillConfig();
    });
  }

  bool get _builds => releaseChannelBuilds(_platform, _channel);

  String get _key => '$_effectiveExecutor/${releaseChannelKey(_platform, _channel)}';

  /// What blocks this platform + channel: the server's check, plus a refusal it sent; null while it is unknown.
  ReleaseReadiness? get _readiness {
    final cfg = _config;
    final refused = _serverMissing[_key];
    ReleaseReadiness? r =
        cfg?.readiness(_platform, _channel, executor: _effectiveExecutor).without(_fixedByForm) ?? (_builds ? null : ReleaseReadiness.ok);
    if (refused != null) r = (r ?? ReleaseReadiness.ok).and(refused);
    return r;
  }

  /// What this version's own values cover (the server applies the same overrides when it re-checks): a workflow id,
  /// a real Play package name, a known track.
  Set<String> get _fixedByForm {
    final out = <String>{};
    if (kWorkflowPattern.hasMatch(_workflow.text.trim())) out.addAll(kCodemagicWorkflowEnvs);
    if (AppReleaseDraft.playFields(_platform, _channel)) {
      final pkg = _package.text.trim();
      if (kPackageNamePattern.hasMatch(pkg) && !pkg.toLowerCase().startsWith('com.example.')) {
        out.addAll(const {'PLAY_PACKAGE_NAME', 'package_name_example'});
      }
      if (kPlayTracks.contains(_track)) out.add('PLAY_TRACK');
    }
    return out;
  }

  bool get _ready => _readiness?.ready ?? false;

  /// A field the readiness depends on changed.
  void _rebuild(String _) => setState(() {});

  AppReleaseDraft get _draft => AppReleaseDraft(
        platform: _platform,
        version: _version.text.trim(),
        buildNumber: int.tryParse(_build.text.trim()),
        notesAr: _notesAr.text.trim(),
        notesEn: _notesEn.text.trim(),
        policy: _policy,
        minSupported: _min.text.trim().isEmpty ? null : _min.text.trim(),
        branch: _branch.text.trim(),
        gate: _gate,
        channel: _channel,
        storeUrl: _url.text.trim(),
        workflow: _workflow.text.trim(),
        track: _track,
        packageName: _package.text.trim(),
        autoPublish: _auto,
        executor: (_config?.supportsRunner ?? false) ? _effectiveExecutor : null,
      );

  Future<void> _submit() async {
    if (_busy || !_ready) return;
    final d = _draft;
    final errs = validateReleaseDraft(d);
    if (_build.text.trim().isNotEmpty && d.buildNumber == null) errs['build_number'] = 'build_number';
    setState(() {
      _errors = {for (final e in errs.entries) e.key: releaseFieldError(e.value)};
      _general = null;
    });
    if (errs.isNotEmpty) {
      showAppNotice(t('راجع الحقول المعلَّمة', 'Check the marked fields'), error: true);
      return;
    }
    final String? password;
    if (identical(widget.askPassword, askReleasePassword)) {
      password = await showSupConfirm(
        context,
        icon: Icons.lock_outline_rounded,
        title: t('أكّد أنه أنت', 'Confirm it is you'),
        message: t('يحتاج البناء والنشر إلى كلمة مرورك، حتى وأنت مسجّل الدخول.', 'Building and publishing need your password, even when signed in.'),
        consequences: [
          SupConseq('${releasePlatformName(d.platform)}، ${d.version}${d.buildNumber == null ? '' : ' (${d.buildNumber})'}', tone: AppTone.info),
          if (d.builds && d.gate == 'test_first')
            SupConseq(t('الاختبارات تزيد ٢٠–٣٠ دقيقة قبل البناء', 'The tests add 20–30 minutes before the build'), tone: AppTone.info),
        ],
        password: true,
        confirmLabel: d.builds ? t('ابدأ البناء', 'Start the build') : t('سجّل الإصدار', 'Save the version'),
      );
    } else {
      password = await widget.askPassword(context);
    }
    if (password == null || password.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      final created = await widget.api.create(d, password: password);
      if (!mounted) return;
      showAppNotice(!d.builds
          ? t('سُجّل الإصدار ${created.label}', 'Version ${created.label} saved')
          : (d.executor == 'runner'
              ? t('أُنشئ الإصدار ${created.label} — ينتظر مشغّل البناء على حاسوبك', 'Version ${created.label} created — waiting for the build runner on your computer')
              : t('أُنشئ الإصدار ${created.label} — بدأ Codemagic بناءه', 'Version ${created.label} created — Codemagic is building it')));
      Navigator.of(context).pop(created);
    } catch (e) {
      final f = ReleaseFailure.from(e);
      if (!mounted) return;
      final field = releaseErrorField(f.code);
      setState(() {
        if (f.code == 'channel_not_configured') {
          // the readiness box lists what the server says is missing; Confirm stays off until a new check
          final refused = ReleaseReadiness.fromJson({...f.extra, 'ready': false});
          _serverMissing[_key] = refused.missing.isEmpty ? const ReleaseReadiness(missing: ['channel_not_configured']) : refused;
        } else if (field != null || f.code == 'config_invalid') {
          // config_invalid names its field (workflow, track, package_name, store_url, branch)
          final at = field ?? '${f.extra['field'] ?? ''}';
          if (at.isEmpty || at == 'config') {
            _general = f.message;
          } else {
            _errors = {..._errors, at: f.message};
          }
        } else {
          _general = f.message;
        }
      });
      showAppNotice(f.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── build ─────────────────────────────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final builds = _builds;
    final last = widget.latest[_platform];
    final readiness = _readiness;
    final needsUrl = AppReleaseDraft.needsUrl(_platform, _channel);
    final what = '${releasePlatformShort(_platform)} · ${releaseChannelName(_platform, _channel)}';
    final checks = <(bool, String)>[
      (
        _ready,
        _ready && builds
            ? t('جاهز: يبني ${releaseExecutorName(_effectiveExecutor)} ‏$what', 'Ready: ${releaseExecutorName(_effectiveExecutor)} builds $what')
            : (_ready ? t('القناة جاهزة', 'The channel is ready') : t('إعداد البناء غير مكتمل', 'The build setup is not complete'))
      ),
      if (last?.buildNumber != null)
        ((int.tryParse(_build.text.trim()) ?? 0) > last!.buildNumber!, t('رقم البناء أكبر من المنشور', 'The build number is above the live one')),
      (_notesAr.text.trim().isNotEmpty && _notesEn.text.trim().isNotEmpty, t('ما الجديد مكتوب بالعربي والإنجليزي', "What's new is written in Arabic and English")),
      if (needsUrl) (_url.text.trim().isNotEmpty, t('رابط المتجر لـ${releasePlatformShort(_platform)}', 'The ${releasePlatformShort(_platform)} store link')),
    ];
    final runners = _config?.runners;
    final online = runners != null && runners.online.isNotEmpty;
    final status = _config == null
        ? null
        : (_config!.supportsRunner
            ? (online ? t('مشغّل البناء متصل', 'The build runner is on') : t('مشغّل البناء متوقف', 'The build runner is off'))
            : (_config!.codemagic.ready ? t('Codemagic متصل', 'Codemagic connected') : t('Codemagic غير متصل', 'Codemagic not connected')));
    final statusOk = _config != null && (_config!.supportsRunner ? online : _config!.codemagic.ready);
    return SupPage(
      key: const ValueKey('release.form'),
      ride: true,
      title: t('البناء والنشر', 'Build and publish'),
      kicker: t('بناء إصدار جديد', 'Build a new version'),
      headline: t('من الكود إلى المتجر بخطوات واضحة', 'From the code to the store in clear steps'),
      line: t('يعمل البناء على خادم البناء، ويطلب كلمة مرورك قبل البدء والنشر.', 'The build runs on the build server and asks for your password before it starts and before it goes live.'),
      actions: [
        if (status != null) SupStatusPill(label: status, ok: statusOk),
        if (widget.onNewToken != null)
          SupHeroButton(icon: Icons.key_rounded, label: t('رمز جديد للخادم', 'New server token'), onTap: widget.onNewToken),
      ],
      body: ListView(
        padding: SupPage.bodyPadding(context),
        children: [
          SupSplit(
            main: [
              SupBox(title: t('المنصات', 'Platforms'), children: [_PlatformCards(selected: _platform, onPick: _pickPlatform)]),
              SupBox(title: t('تفاصيل الإصدار', 'Version details'), children: [
                SupFields([
                  _Field(
                    fieldKey: 'release.version',
                    controller: _version,
                    label: t('رقم الإصدار', 'Version'),
                    hint: '1.4.0',
                    helper: last == null ? t('أول إصدار لهذه المنصة', 'The first version for this platform') : t('الأحدث الآن: ${last.label}', 'Newest now: ${last.label}'),
                    ltr: true,
                    error: _errors['version'],
                    keyboard: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  _Field(
                    fieldKey: 'release.build',
                    controller: _build,
                    onChanged: _rebuild,
                    label: t('رقم البناء', 'Build number'),
                    hint: '52',
                    helper: last?.buildNumber == null ? null : t('زِدناه ١ تلقائيًا', 'Raised by one for you'),
                    ltr: true,
                    error: _errors['build_number'],
                    keyboard: TextInputType.number,
                    digitsOnly: true,
                  ),
                  AppDropdown<String>(
                    key: const ValueKey('release.channel'),
                    value: _channel,
                    decoration: InputDecoration(labelText: t('قناة التنزيل', 'Download channel'), helperText: releaseChannelHint(_platform, _channel)),
                    items: [
                      for (final ch in releaseChannelsFor(_platform))
                        DropdownMenuItem(
                          value: ch,
                          child: Text(
                            releaseChannelBuilds(_platform, ch) ? releaseChannelName(_platform, ch) : '${releaseChannelName(_platform, ch)} (${t('تسجيل فقط', 'Record only')})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => v == null ? null : _pickChannel(v),
                  ),
                ]),
                if (_channel == 'store' && builds) ...[
                  SupNote(key: const ValueKey('release.store_note'), dense: true, icon: Icons.gavel_rounded, text: releaseStoreReviewNote(_platform)),
                  AppSpace.gapSm,
                ],
                _Field(fieldKey: 'release.notes_ar', controller: _notesAr, onChanged: _rebuild, label: t('ما الجديد (عربي)', "What's new (Arabic)"), maxLines: 3, rtl: true),
                _Field(fieldKey: 'release.notes_en', controller: _notesEn, onChanged: _rebuild, label: t('ما الجديد (English)', "What's new (English)"), maxLines: 3, ltr: true),
                SupFields(cols: 2, [
                  AppDropdown<String>(
                    key: const ValueKey('release.policy'),
                    value: _policy,
                    decoration: InputDecoration(labelText: t('سياسة التحديث', 'Update policy'), helperText: releasePolicyHint(_policy)),
                    items: [
                      for (final p in const ['optional', 'recommended', 'must'])
                        DropdownMenuItem(value: p, child: Text(releasePolicyName(p), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _policy = v ?? _policy),
                  ),
                  _Field(
                    fieldKey: 'release.min_supported',
                    controller: _min,
                    label: t('أقل إصدار مدعوم', 'Minimum supported version'),
                    hint: '1.2.0',
                    helper: t('اختياري: ما دونه يُلزَم بالتحديث', 'Optional: anything older must update'),
                    ltr: true,
                    error: _errors['min_supported'],
                  ),
                  if (builds)
                    _Field(
                      fieldKey: 'release.branch',
                      controller: _branch,
                      label: t('الفرع', 'Branch'),
                      helper: t('الموقع المنشور الآن مبني من الفرع $kLiveSiteBranch', 'The live site is currently built from $kLiveSiteBranch'),
                      ltr: true,
                      error: _errors['branch'],
                    ),
                  if (builds && AppReleaseDraft.playFields(_platform, _channel))
                    AppDropdown<String>(
                      key: const ValueKey('release.track'),
                      value: _track,
                      decoration: InputDecoration(labelText: t('مسار Google Play', 'Google Play track'), errorText: _errors['track']),
                      items: [
                        for (final tr in kPlayTracks)
                          DropdownMenuItem(value: tr, child: Text(releaseTrackName(tr), maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _track = v ?? _track),
                    ),
                  if (!builds && needsUrl)
                    _Field(
                      fieldKey: 'release.store_url',
                      controller: _url,
                      label: _channel == 'store' ? t('رابط المتجر', 'Store link') : t('رابط الملف (اختياري)', 'File link (optional)'),
                      hint: 'https://',
                      helper: t('ما يفتحه زر «حدّث الآن» في التطبيق', "What the app's Update button opens"),
                      ltr: true,
                      keyboard: TextInputType.url,
                      error: _errors['store_url'],
                    ),
                ]),
                AppSwitchTile(
                  key: const ValueKey('release.auto_publish'),
                  title: builds
                      ? (_channel == 'store'
                          ? t('اعتبره منشورًا حين ينتهي الرفع إلى المتجر', 'Mark it live when the store upload finishes')
                          : t('انشر تلقائيًا عند نجاح البناء', 'Publish automatically when the build succeeds'))
                      : t('اجعله المنشور فور حفظه', 'Make it live as soon as it is saved'),
                  subtitle: t('وإلا يبقى «جاهزًا» حتى تضغط «انشره الآن»', 'Otherwise it stays Ready until you press Make live'),
                  value: _auto,
                  onChanged: (v) => setState(() => _auto = v),
                ),
              ]),
              if (builds) _buildSection(context),
            ],
            side: [
              SupBox(
                key: const ValueKey('release.checks'),
                title: t('الجاهزية', 'Readiness'),
                children: [
                  for (final (ok, text) in checks)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                      child: Row(children: [
                        Icon(ok ? Icons.check_rounded : Icons.warning_amber_rounded,
                            size: AppIconSize.md, color: appKitTone(context, ok ? AppTone.success : AppTone.warning).ink),
                        AppSpace.gapXs,
                        Expanded(child: Text(text, style: AppType.row(context).copyWith(color: c.textDark))),
                      ]),
                    ),
                  if (!_ready) ...[
                    AppSpace.gapXs,
                    ReleaseReadinessBox(
                      key: const ValueKey('release.readiness'),
                      builds: builds,
                      builder: releaseExecutorName(_effectiveExecutor),
                      readiness: readiness,
                      loading: _config == null && _configError == null && builds,
                      error: _config == null && builds ? _configError : null,
                      onRetry: _loadConfig,
                      what: what,
                    ),
                  ],
                  AppSpace.gapSm,
                  _SubmitBar(
          error: _general,
          busy: _busy,
          enabled: _ready,
          disabledHint: _ready
              ? null
              : (readiness == null
                  ? (_configError != null
                      ? t('تعذّر التحقق من إعداد البناء — أعد المحاولة أعلاه', 'Could not check the build setup — retry above')
                      : t('يجري التحقق من إعداد البناء…', 'Checking the build setup…'))
                  : t('هذه القناة غير جاهزة بعد — ما ينقصها مذكور أعلاه', 'This channel is not ready yet — what is missing is listed above')),
          label: builds ? t('ابدأ البناء', 'Start the build') : t('سجّل الإصدار', 'Save the version'),
          onSubmit: _submit,
        ),
                ],
              ),
              if (widget.recent.isNotEmpty)
                SupBox(title: t('آخر الإصدارات', 'Latest releases'), children: [
                  for (var i = 0; i < widget.recent.length && i < 4; i++)
                    SupRow(last: i == widget.recent.length - 1 || i == 3, children: [
                      Flexible(
                        child: Text(widget.recent[i].label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.ltr,
                            style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                      ),
                      Expanded(
                        child: Text(releasePlatformShort(widget.recent[i].platform),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark)),
                      ),
                      if (widget.recent[i].createdAt != null) Text(AppTime.date(widget.recent[i].createdAt!, pattern: 'd MMM'), style: AppType.meta(context)),
                      Flexible(flex: 2, child: Align(alignment: AlignmentDirectional.centerEnd, child: FittedBox(fit: BoxFit.scaleDown, child: releaseChipOf(widget.recent[i])))),
                    ]),
                ]),
            ],
          ),
        ],
      ),
    );
  }

  /// D-146: "Build on" — your computer (free) or Codemagic, with a note when no runner for this platform is on.
  Widget _executorPicker(BuildContext context) {
    final c = context.colors;
    final runners = _config?.runners ?? const ReleaseRunners();
    final noRunner = _executor == 'runner' && !runners.onlineFor(_platform);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(t('يُبنى على', 'Build on'), style: AppType.row(context).copyWith(fontFamily: AppFonts.family, fontWeight: FontWeight.w700)),
      const SizedBox(height: AppSpace.xs),
      _ChoiceGrid(
        minWidth: 280,
        children: [
          for (final ex in kReleaseExecutors)
            _ChoiceCard(
              key: ValueKey('release.executor.$ex'),
              icon: ex == 'runner' ? Icons.computer_rounded : Icons.cloud_outlined,
              title: releaseExecutorName(ex),
              subtitle: releaseExecutorHint(ex),
              selected: _executor == ex,
              onTap: () => setState(() {
                _executor = ex;
                _general = null;
              }),
            ),
        ],
      ),
      if (noRunner) ...[
        const SizedBox(height: AppSpace.sm),
        AppBanner(
          key: const ValueKey('release.runner_off'),
          icon: Icons.power_settings_new_rounded,
          color: c.warning,
          text: t('لا يعمل الآن مشغّل يبني ${releasePlatformShort(_platform)}. يُنشأ الإصدار وينتظر في الطابور حتى تشغّل tools/runner/nextbrain_runner.py على حاسوبك.',
              'No runner that builds ${releasePlatformShort(_platform)} is on now. The version is created and waits in the queue until you start tools/runner/nextbrain_runner.py on your computer.'),
        ),
      ],
    ]);
  }

  /// Who builds it, the workflow, the package name and store link, the gate — the server's defaults, editable for this
  /// version (never a secret).
  Widget _buildSection(BuildContext context) {
    final play = AppReleaseDraft.playFields(_platform, _channel);
    final store = _channel == 'store';
    return SupBox(
      title: t('خيارات البناء', 'Build options'),
      children: [
        if ((_config?.supportsRunner ?? false) && !store) ...[_executorPicker(context), AppSpace.gapSm],
        _ChoiceGrid(
          minWidth: 280,
          children: [
            _ChoiceCard(
              key: const ValueKey('release.gate.test_first'),
              icon: Icons.fact_check_outlined,
              title: releaseGateName('test_first'),
              subtitle: t('تُشغَّل الاختبارات قبل البناء؛ تضيف ٢٠–٣٠ دقيقة لكنها توقف إصدارًا معطوبًا',
                  'The tests run before the build; 20–30 minutes more, but a broken version is stopped'),
              selected: _gate == 'test_first',
              onTap: () => setState(() => _gate = 'test_first'),
            ),
            _ChoiceCard(
              key: const ValueKey('release.gate.direct'),
              icon: Icons.bolt_rounded,
              title: releaseGateName('direct'),
              subtitle: t('يبني ويرفع فورًا دون اختبارات، للإصلاحات العاجلة على فرع مُختبَر',
                  'Builds and uploads at once, no tests: for urgent fixes on a branch already tested'),
              selected: _gate == 'direct',
              onTap: () => setState(() => _gate = 'direct'),
            ),
          ],
        ),
        AppSpace.gapSm,
        SupFields(cols: 2, [
          _Field(
            fieldKey: 'release.workflow',
            controller: _workflow,
            onChanged: _rebuild,
            label: _effectiveExecutor == 'runner' ? t('سير العمل', 'Workflow') : t('سير العمل في Codemagic', 'Codemagic workflow'),
            hint: releaseDefaultWorkflow(_platform, _channel),
            helper: t('كما في codemagic.yaml', 'As in codemagic.yaml'),
            ltr: true,
            error: _errors['workflow'],
          ),
          if (play)
            _Field(
              fieldKey: 'release.package_name',
              controller: _package,
              onChanged: _rebuild,
              label: t('اسم الحزمة', 'Package name'),
              hint: 'com.doubley.nextbrain',
              helper: t('يُسجَّل مع الإصدار؛ تغيير معرّف التطبيق قرار منفصل', 'Recorded with the version; changing the app id is a separate decision'),
              ltr: true,
              error: _errors['package_name'],
            ),
          if (store)
            _Field(
              fieldKey: 'release.store_url',
              controller: _url,
              label: _platform == 'android' ? t('رابط التطبيق على Google Play', 'Google Play link') : t('رابط التطبيق على App Store', 'App Store link'),
              hint: 'https://',
              helper: t('ما يفتحه زر «حدّث الآن» في التطبيق', "What the app's Update button opens"),
              ltr: true,
              keyboard: TextInputType.url,
              error: _errors['store_url'],
            ),
        ]),
      ],
    );
  }
}

/// The workflow id codemagic.yaml gives a platform + channel (the field's hint when the server sends no default).
String releaseDefaultWorkflow(String platform, String channel) => switch (platform) {
      'android' => channel == 'store' ? 'android-store' : 'android-website',
      'ios' => 'ios-store',
      'web' => 'web-website',
      'linux' => 'linux-website',
      'windows' => 'windows-website',
      _ => '',
    };

/// "Ready to build" or what is missing on the server (env names for the owner, sentences for the admin), the check
/// still running, or a check that failed with a Retry — drawn from plain values (test/ui/app_releases_layout_test.dart).
class ReleaseReadinessBox extends StatelessWidget {
  /// The server's own sentence for the item (it sends one per item, parallel to `missing`), else ours.
  static String _text(ReleaseReadiness r, String item) {
    final own = r.reasonFor(item, AppConfig.lang);
    return own.isNotEmpty ? own : releaseMissingText(item);
  }

  const ReleaseReadinessBox({
    super.key,
    required this.builds,
    required this.readiness,
    required this.what,
    this.builder = 'Codemagic',
    this.loading = false,
    this.error,
    this.onRetry,
  });

  /// Codemagic builds this channel (a recorded-only one needs no setup and shows nothing when ready).
  final bool builds;
  final ReleaseReadiness? readiness;

  /// "Android · Google Play"
  final String what;

  /// Who builds it: "Codemagic" or "My computer (free)" (D-146).
  final String builder;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = readiness;
    if (loading && r == null) {
      return AppBanner(icon: Icons.hourglass_top_rounded, color: c.textMedium, text: t('يجري التحقق من إعداد البناء…', 'Checking the build setup…'));
    }
    if (r == null) {
      // the Retry button under the sentence (beside it, a large text size squeezes the sentence to nothing)
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppBanner(
          icon: Icons.cloud_off_rounded,
          color: c.warning,
          text: t('تعذّر التحقق من إعداد البناء، فلا يمكن البدء الآن', 'Could not check the build setup, so a build cannot start now') +
              (error == null || error!.isEmpty ? '' : ' — ${error!}'),
        ),
        if (onRetry != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              key: const ValueKey('release.readiness.retry'),
              onPressed: onRetry,
              style: TextButton.styleFrom(foregroundColor: c.primary, minimumSize: const Size(48, AppTouch.min)),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(t('أعد المحاولة', 'Retry'), style: TextStyle(fontFamily: AppFonts.family, fontWeight: FontWeight.w700)),
            ),
          ),
      ]);
    }
    if (r.ready) {
      if (!builds) return const SizedBox.shrink();
      return AppBanner(
        icon: Icons.check_circle_outline_rounded,
        color: c.success,
        text: t('جاهز: يبني $builder ‏$what', 'Ready: $builder builds $what'),
      );
    }
    final col = c.danger;
    final meta = AppType.meta(context).copyWith(fontFamily: AppFonts.family, height: 1.4);
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.xs),
        decoration: BoxDecoration(
          color: appTintOn(context, col),
          borderRadius: AppRadius.cardAll,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.block_rounded, size: AppIconSize.md, color: appInkOn(context, col, appTintOn(context, col))),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('غير جاهز بعد: $what', 'Not ready yet: $what'),
                    style: AppType.row(context).copyWith(fontFamily: AppFonts.family, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpace.xxs),
                Text(t('زر الإنشاء متوقف حتى يُضبط ما يلي في ‎.env.production على الخادم (أو في Codemagic):',
                        'The Create button stays off until these are set in .env.production on the server (or in Codemagic):'),
                    style: meta),
              ]),
            ),
          ]),
          const SizedBox(height: AppSpace.xs),
          for (final m in r.missing)
            Padding(
              key: ValueKey('release.readiness.missing.$m'),
              padding: const EdgeInsetsDirectional.only(start: AppSpace.lg, bottom: AppSpace.xs),
              child: Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(_text(r, m), style: AppType.row(context).copyWith(fontFamily: AppFonts.family, height: 1.4)),
                  if (releaseMissingIsEnv(m))
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppBorder.focus),
                      decoration: BoxDecoration(color: c.inputBg, borderRadius: AppRadius.chipAll),
                      child: Text(m,
                          textDirection: TextDirection.ltr,
                          style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                    ),
                ],
              ),
            ),
        ]),
      ),
    );
  }
}

// ── pieces ────────────────────────────────────────────────────────────────────────────────────────────────────

class _Field extends StatelessWidget {
  const _Field({
    required this.fieldKey,
    required this.controller,
    required this.label,
    this.hint,
    this.helper,
    this.error,
    this.maxLines = 1,
    this.ltr = false,
    this.rtl = false,
    this.keyboard,
    this.digitsOnly = false,
    this.onChanged,
  });

  final String fieldKey;
  final TextEditingController controller;
  final String label;
  final String? hint, helper, error;
  final int maxLines;
  final bool ltr, rtl, digitsOnly;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppFieldLabel(label),
        TextField(
          key: ValueKey(fieldKey),
          controller: controller,
          onChanged: onChanged,
          maxLines: maxLines,
          minLines: maxLines > 1 ? 2 : 1,
          keyboardType: maxLines > 1 ? TextInputType.multiline : keyboard,
          inputFormatters: digitsOnly ? [FilteringTextInputFormatter.digitsOnly] : null,
          textDirection: ltr ? TextDirection.ltr : (rtl ? TextDirection.rtl : null),
          style: appFieldTextStyle(context).copyWith(fontFamilyFallback: AppFonts.fallback), // Arabic notes in an English UI
          decoration: appFieldDecoration(context, hint: hint, helper: helper, errorText: error),
        ),
      ]),
    );
  }
}

/// Lays [children] out in as many equal columns as fit at [minWidth] each.
class _ChoiceGrid extends StatelessWidget {
  const _ChoiceGrid({required this.children, this.minWidth = 200});

  final List<Widget> children;
  final double minWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cols = (box.maxWidth / minWidth).floor().clamp(1, children.length);
        const gap = AppSpace.xs;
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [for (final ch in children) SizedBox(width: w, child: ch)]);
      });
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final col = c.primary;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? appTintOn(context, col) : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardAll,
          side: BorderSide(color: selected ? col : c.divider, width: selected ? AppBorder.strong : AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: selected ? appInkOn(context, col, appTintOn(context, col)) : c.textMedium, size: AppIconSize.lg),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AppType.row(context).copyWith(fontFamily: AppFonts.family, fontWeight: FontWeight.w700)),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: AppSpace.xxs),
                    Text(subtitle!, style: AppType.meta(context).copyWith(fontFamily: AppFonts.family, height: 1.4)),
                  ],
                ]),
              ),
              const SizedBox(width: AppSpace.xxs),
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                  size: 20, color: selected ? col : c.textLight),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The platforms as square tiles (the reference's `.re-plat`): six to a row on wide windows, three on a phone; the
/// chosen one's line under them.
class _PlatformCards extends StatelessWidget {
  const _PlatformCards({required this.selected, required this.onPick});

  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final c = context.colors;
        final cols = box.maxWidth >= AppWidth.strip ? kReleasePlatformOrder.length : 3;
        const gap = AppSpace.xs;
        final w = ((box.maxWidth - gap * (cols - 1)) / cols).floorToDouble();
        final hint = selected == 'ios' ? t('تطبيق الويب للآيفون', 'The web app for iPhone') : releasePlatformHint(selected);
        final on = appKitTone(context, AppTone.warning);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: gap, runSpacing: gap, children: [
            for (final p in kReleasePlatformOrder)
              SizedBox(
                width: w,
                child: Semantics(
                  selected: selected == p,
                  button: true,
                  child: Material(
                    key: ValueKey('release.platform.$p'),
                    color: selected == p ? on.tint : c.cardBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.tile),
                      side: BorderSide(
                          color: selected == p ? on.color : c.divider, width: selected == p ? AppBorder.strong : AppBorder.hairline),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onPick(p),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.sm),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          SupGlyph(releasePlatformIcon(p), tone: AppTone.neutral),
                          const SizedBox(height: AppSpace.xs),
                          Text(releasePlatformShort(p),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                          if (!releaseChannelsFor(p).any((ch) => releaseChannelBuilds(p, ch)))
                            Text(t('تسجيل فقط', 'Record only'),
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
          if (hint.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs, top: AppSpace.xs),
              child: Text(hint, style: AppType.meta(context).copyWith(height: 1.4)),
            ),
        ]);
      });
}

class _SubmitBar extends StatelessWidget {
  const _SubmitBar({required this.label, required this.onSubmit, this.busy = false, this.error, this.enabled = true, this.disabledHint});

  final String label;
  final VoidCallback onSubmit;
  final bool busy;
  final String? error;

  /// false: the chosen platform + channel is not ready (the button is off and [disabledHint] says why).
  final bool enabled;
  final String? disabledHint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final content = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (error != null) ...[
        AppBanner(key: const ValueKey('release.error'), icon: Icons.error_outline_rounded, color: c.danger, text: error!),
        const SizedBox(height: AppSpace.xs),
      ],
      if (!enabled && disabledHint != null) ...[
        Text(disabledHint!,
            key: const ValueKey('release.submit.hint'),
            textAlign: TextAlign.center,
            style: AppType.meta(context).copyWith(fontFamily: AppFonts.family, color: c.textMedium)),
        const SizedBox(height: AppSpace.xs),
      ],
      AppPrimaryButton(
        key: const ValueKey('release.submit'),
        label: label,
        icon: Icons.rocket_launch_rounded,
        busy: busy,
        onPressed: busy || !enabled ? null : onSubmit,
      ),
    ]);
    return content;
  }
}
