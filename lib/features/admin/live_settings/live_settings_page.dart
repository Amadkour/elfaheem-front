// lib/features/admin/live_settings/live_settings_page.dart
//
// Admin › App configuration › "Live performance" (D-089, super admin only, kill switch `admin.live_settings`).
//
//   LiveSettingsPage   loads GET /api/v1/admin/live-settings, keeps the edited draft, saves only the changed fields,
//                      "Reset to recommended" ({reset: true}); skeleton while loading, retry on an error, a "needs a
//                      server update" banner on a bare 404 / 405
//   LiveUsageCard      the dark card over the hero's lower edge: what one viewer downloads with these settings, the
//                      teacher's upload, an hour per viewer, where the weak-network fallback starts, and a stacked bar
//   LiveSettingsView   plain values → the page body (what the layout harness and the visual renders pump): the fixed
//                      rules (when the server sends them), the jump chips, Video (codec cards · weak network), Cameras
//                      beside Screen share and audio, Recording; every field says the recommended value while it
//                      differs; the bar with Undo and Save once something changed
//
// Model, estimates and API: live_settings_draft.dart. Tests: test/org/live_settings_test.dart,
// test/ui/live_settings_layout_test.dart; renders test/visual/live_settings_golden_test.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show AppConfig, Trans;
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appNumber, appPercent;
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase;

import '../admin_common.dart' show t;
import '../cfg_common.dart';
import 'live_settings_draft.dart';
import '../sup/sup_kit.dart';
import '../sup/sup_parts_d.dart';

export 'live_settings_draft.dart' show kLiveSettingsFeatureKey;

// ── Page ─────────────────────────────────────────────────────────────────────

class LiveSettingsPage extends StatefulWidget {
  const LiveSettingsPage({super.key, this.api = const LiveSettingsApi()});

  final LiveSettingsApi api;

  @override
  State<LiveSettingsPage> createState() => _LiveSettingsPageState();
}

class _LiveSettingsPageState extends State<LiveSettingsPage> {
  LiveSettingsInfo? _info;
  LiveSettingsDraft? _draft;
  Object? _error;
  bool _missing = false;
  bool _saving = false;

  int get _pending {
    final info = _info, draft = _draft;
    return info == null || draft == null ? 0 : draft.differencesFrom(info.settings);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_info != null && _pending > 0) {
      final ok = await appConfirm(context,
          message: t('لديك تغييرات لم تُحفظ. التحديث سيتجاهلها. متابعة؟', 'You have unsaved changes. Refreshing discards them. Continue?'));
      if (!ok || !mounted) return;
    }
    setState(() => _error = null);
    try {
      final info = await widget.api.load();
      if (!mounted) return;
      setState(() {
        _info = info;
        _draft = info.settings;
        _missing = false;
      });
    } catch (e) {
      if (!mounted) return;
      final ex = ApiException.from(e);
      // a failed refresh keeps the form that is on screen
      if (_info != null) {
        showAppNotice(ex.message, error: true);
        return;
      }
      setState(() {
        _missing = ex.statusCode == 404 || ex.statusCode == 405;
        _error = ex;
      });
    }
  }

  Future<void> _apply(Future<LiveSettingsInfo> Function() call, String done) async {
    setState(() => _saving = true);
    try {
      final info = await call();
      if (!mounted) return;
      setState(() {
        _info = info;
        _draft = info.settings;
      });
      showAppNotice(done);
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() async {
    final info = _info, draft = _draft;
    if (info == null || draft == null) return;
    final changes = draft.changesFrom(info.settings);
    if (changes.isEmpty) return;
    await _apply(() => widget.api.save(changes),
        t('حُفظت الإعدادات — تطبَّق على الدخول التالي', 'Saved — applies to the next join'));
  }

  Future<void> _reset() async {
    final ok = await appConfirm(
      context,
      message: t(
          'إعادة كل الإعدادات إلى القيم المستحسنة؟ مكان التسجيل يعود إلى الإعداد الافتراضي للخادم. الحصص الجارية تكمل كما بدأت.',
          'Put every setting back to the recommended value? Where classes are recorded goes back to the server\'s '
              'default. Classes already running finish the way they started.'),
      confirmLabel: t('الرجوع إلى المستحسن', 'Reset to recommended'),
    );
    if (!ok || !mounted) return;
    await _apply(widget.api.reset, t('عادت الإعدادات إلى المستحسن', 'Back to the recommended settings'));
  }

  @override
  Widget build(BuildContext context) {
    final info = _info, draft = _draft;
    Widget body;
    if (_missing) {
      body = cfgErrorState(_error, onRetry: _load);
    } else if (info == null || draft == null) {
      body = _error != null ? cfgErrorState(_error, onRetry: _load) : const AppListSkeleton(items: 6, withAvatar: false);
    } else {
      body = LiveSettingsView(
        draft: draft,
        saved: info.settings,
        recommended: info.recommended,
        stored: info.stored,
        envRecordingMode: info.envRecordingMode,
        rules: info.rules,
        showUsage: false,
        saving: _saving,
        onChanged: (d) => setState(() => _draft = d),
        onSave: _save,
        onDiscard: () => setState(() => _draft = info.settings),
      );
    }
    final pending = _pending;
    // the hero: ONE way back to the recommended set and the live classes' figures (a server without them: figures of
    // the draft); Save and Undo sit in the view's bar
    return SupPage(
      kicker: 'a2e_sys_live_kicker'.tr,
      headline: 'a2e_sys_live_head'.tr,
      line: 'a2e_sys_live_line'.tr,
      title: liveSettingsTitle(),
      width: AppWidth.wide,
      onRefresh: _load,
      dirty: pending > 0,
      body: body,
      overlap: info == null || draft == null ? null : LiveUsageCard(draft: draft, recommended: info.recommended),
      actions: [
        if (info != null)
          SupHeroButton(
            key: const ValueKey('live_settings.reset'),
            icon: DirIcons.undo,
            label: 'a2e_sys_live_reset'.tr,
            onTap: _saving || draft?.differencesFrom(info.recommended) == 0 ? null : _reset,
          ),
      ],
      stats: info == null || draft == null ? const [] : liveSettingsHeroStats(draft, info.recommended, info.stats),
    );
  }
}

/// The hero's four figures: the live classes' own ([live]: only what the server really counts), then the draft's.
List<AppHeroStat> liveSettingsHeroStats(LiveSettingsDraft d, LiveSettingsDraft recommended, [LiveStats? live]) {
  final own = [
    if (live != null) AppHeroStat(value: appNumber(live.running), label: t('حصة جارية الآن', 'Classes running now')),
    if (live?.smoothPct case final v?) AppHeroStat(value: appPercent(v, decimals: 1), label: t('جلسات بلا انقطاع', 'Sessions with no drop')),
    if (live?.latencyMs case final v?) AppHeroStat(value: '${appNumber(v)} ms', label: t('متوسط التأخير', 'Average delay')),
    if (live?.weakPct case final v?) AppHeroStat(value: appPercent(v), label: t('طلاب على شبكة ضعيفة', 'Students on a weak network')),
  ];
  return [...own, ..._draftStats(d, recommended)].take(4).toList();
}

List<AppHeroStat> _draftStats(LiveSettingsDraft d, LiveSettingsDraft recommended) {
  final b = estimateBandwidth(d);
  return [
    AppHeroStat(value: mbitText(b.perViewerKbps), label: 'a2e_sys_live_s_viewer'.tr),
    AppHeroStat(value: d.cameraMaxHost, label: 'a2e_sys_live_s_cam'.tr),
    AppHeroStat(value: d.videoCodec == 'h264' ? 'H.264' : d.videoCodec.toUpperCase(), label: 'a2e_sys_live_s_codec'.tr),
    AppHeroStat(value: appNumber(d.differencesFrom(recommended)), label: 'a2e_sys_live_s_away'.tr),
  ];
}

String liveSettingsTitle() => t('أداء البث المباشر', 'Live performance');

// ── View (plain values) ──────────────────────────────────────────────────────

class LiveSettingsView extends StatelessWidget {
  const LiveSettingsView({
    super.key,
    required this.draft,
    required this.saved,
    required this.onChanged,
    required this.onSave,
    this.recommended = LiveSettingsDraft.recommended,
    this.stored = const {},
    this.envRecordingMode,
    this.saving = false,
    this.onDiscard,
    this.rules = const [],
    this.showUsage = true,
  });

  final LiveSettingsDraft draft;
  final LiveSettingsDraft saved;
  final LiveSettingsDraft recommended;
  final Set<String> stored;
  final String? envRecordingMode;
  final bool saving;
  final ValueChanged<LiveSettingsDraft> onChanged;
  final VoidCallback onSave;
  final VoidCallback? onDiscard;

  /// The fixed rules of a live class; the card is hidden without them.
  final List<LiveRule> rules;

  /// The usage card on top of the list (the page hangs it over its hero instead).
  final bool showUsage;

  /// The jump list: the same order as the sections' keys.
  static List<String> get sectionNames => [
        t('الفيديو', 'Video'),
        t('الكاميرات', 'Cameras'),
        t('مشاركة الشاشة', 'Screen share'),
        t('الصوت', 'Audio'),
        t('التسجيل', 'Recording'),
      ];

  @override
  Widget build(BuildContext context) => _JumpScope(
        count: sectionNames.length,
        builder: (context, keys, jump, at) => _build(context, keys, jump, at),
      );

  Widget _build(BuildContext context, List<GlobalKey> keys, void Function(int) jump, int at) {
    final pending = draft.differencesFrom(saved);
    final names = sectionNames;
    Widget keyed(int i, Widget w) => KeyedSubtree(key: keys[i], child: w);
    final children = <Widget>[
      if (showUsage) ...[LiveUsageCard(draft: draft, recommended: recommended), AppSpace.gapMd],
      if (rules.isNotEmpty) ...[_rulesCard(), AppSpace.gapMd],
      // each chip carries its own touch room
      Wrap(spacing: AppSpace.xs, children: [
        for (var i = 0; i < names.length; i++) AppChoiceChip(label: names[i], selected: i == at, onTap: () => jump(i)),
      ]),
      AppSpace.gapXs,
      keyed(0, _videoSection(context)),
      AppSpace.gapMd,
      SupGrid(children: [
        keyed(1, _camerasSection()),
        // one card in the design: the Audio chip lands on it too
        keyed(2, KeyedSubtree(key: keys[3], child: _screenSection())),
      ]),
      AppSpace.gapMd,
      keyed(4, _recordingSection()),
    ];
    return SupSaveDock(
      bar: pending > 0
          ? SupSaveBar(
              count: pending,
              busy: saving,
              note: t('تُطبَّق على الحصص التي تبدأ بعد الحفظ', 'They apply to the classes that start after you save'),
              onUndo: saving ? null : onDiscard,
              onSave: saving ? null : onSave,
            )
          : null,
      child: ListView(
        // every section stays built, so the jump list can scroll to any of them
        scrollCacheExtent: const ScrollCacheExtent.pixels(100000),
        padding: SupPage.bodyPadding(context, fab: true),
        children: children,
      ),
    );
  }

  // ── sections ──

  Widget _rulesCard() {
    final ar = AppConfig.lang == 'ar';
    return SupPanel(
      title: t('قواعد الحصة المباشرة', 'Rules of a live class'),
      trailing: SupTag(t('ثابتة لكل الدورات', 'Fixed for every course')),
      children: [
        SupGrid(columns: rules.length.clamp(1, 3), stretch: false, gap: AppSpace.sm, children: [
          for (final x in rules)
            SupField(
              label: ar ? x.titleAr : x.titleEn,
              helper: appDigits(ar ? x.helpAr : x.helpEn),
              child: SupBox(text: appDigits(ar ? x.valueAr : x.valueEn)),
            ),
        ]),
      ],
    );
  }

  Widget _videoSection(BuildContext context) {
    SupOptionCard codec(String v, String title, List<(String, bool)> points) => SupOptionCard(
          key: ValueKey('live.codec.$v'),
          title: title,
          selected: draft.videoCodec == v,
          badge: recommended.videoCodec == v ? SupTag(t('المستحسن', 'Recommended'), tone: context.colors.kit.ok) : null,
          points: points,
          onTap: () => onChanged(draft.copyWith(videoCodec: v)),
        );
    return SupPanel(title: t('الفيديو', 'Video'), children: [
      SupGrid(columns: 3, gap: AppSpace.sm, children: [
        codec('vp8', 'VP8', [
          (t('يعمل على كل الأجهزة', 'Works on every device'), true),
          (t('خفيف على الهواتف القديمة', 'Light on older phones'), true),
          (t('جودة أقل بالسرعة نفسها', 'A softer picture at the same speed'), false),
        ]),
        codec('h264', 'H.264', [
          (t('تسريع بالعتاد في الهواتف', 'Phones encode it in hardware'), true),
          (t('بطارية أقل لمن يبث', 'Less battery for whoever broadcasts'), true),
          (t('بيانات أكثر بنحو ${appPercent(10)}', 'About 10 % more data'), false),
        ]),
        codec('vp9', 'VP9', [
          (t('الصورة نفسها ببيانات أقل بنحو ${appPercent(30)}', 'The same picture with about 30 % less data'), true),
          (t('ممتاز للشاشة المشتركة', 'Excellent for a shared screen'), true),
          (t('ثقيل على الأجهزة الضعيفة', 'Heavy on weak devices'), false),
        ]),
      ]),
      SupField(
        label: t('عند ضعف شبكة الطالب', "When a student's network gets weak"),
        helper: draft.weakNetwork == 'audio_first'
            ? t('تحت نحو ${appNumber(.35, decimals: 2)} ميجابت يبقى الصوت فقط مع زر «إظهار الفيديو».',
                'Below about 0.35 Mbit/s viewers keep the voice, with a "Show video" button.')
            : t('ينزل الفيديو إلى 360p ثم 180p ولا يتوقف، والصوت يبقى واضحًا.',
                'Video drops to 360p, then 180p, and never stops; the voice stays clear.'),
        child: SupSegment<String>(
          key: const ValueKey('live.weak'),
          options: {
            'adaptive': t('خفض الجودة تدريجيًا', 'Step the video down'),
            'audio_first': t('الصوت أولًا وإيقاف الفيديو', 'Voice first, video off'),
          },
          value: draft.weakNetwork,
          onChanged: (v) => onChanged(draft.copyWith(weakNetwork: v)),
        ),
      ),
    ]);
  }

  /// Fields side by side (each carries its own bottom room).
  Widget _fields(List<Widget> children, {int columns = 2}) => SupGrid(
      columns: columns,
      stretch: false,
      gap: AppSpace.sm,
      runGap: 0,
      min: columns == 3 ? AppWidth.strip : AppWidth.control,
      children: children);

  /// A picker with a line under it: what the chosen value means, or the recommended one while it differs.
  Widget _pick<T>(String key, String label, T? value, Map<T, String> options, ValueChanged<T?> onPick, {String? help}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppPicker<T>(key: ValueKey('live.$key'), label: label, value: value, options: options, onChanged: onPick),
        if (help != null) _Help(help),
      ]);

  Widget _camerasSection() => SupPanel(title: t('الكاميرات', 'Cameras'), gap: AppSpace.xs, children: [
        _fields([
          _pick<String>('cam_host', t('أعلى جودة لكاميرا المعلم', "Teacher's camera, at most"), draft.cameraMaxHost,
              {for (final v in kHostCameraCaps) v: v}, (v) => onChanged(draft.copyWith(cameraMaxHost: v)),
              help: _recHint(draft.cameraMaxHost, recommended.cameraMaxHost)),
          _pick<String>('cam_student', t('أعلى جودة للطلاب', "Students' cameras, at most"), draft.cameraMaxParticipant,
              {for (final v in kParticipantCameraCaps) v: v}, (v) => onChanged(draft.copyWith(cameraMaxParticipant: v)),
              help: _recHint(draft.cameraMaxParticipant, recommended.cameraMaxParticipant)),
          _pick<int>('cam_fps', t('الإطارات في الثانية', 'Frames per second'), draft.cameraFps,
              {for (final v in kCameraFps) v: appNumber(v)}, (v) => onChanged(draft.copyWith(cameraFps: v)),
              help: _recHint(appNumber(draft.cameraFps), appNumber(recommended.cameraFps))),
          // the host's own rate (D-1643): Automatic follows the field beside it; once a rate is saved only Reset brings
          // Automatic back (the server keeps a stored value until a reset)
          _pick<int>(
              'cam_fps_host',
              t('إطارات كاميرا المعلم', "Teacher's camera frames"),
              draft.cameraFpsHost ?? 0,
              {
                if (saved.cameraFpsHost == null)
                  0: t('تلقائي (${appNumber(derivedHostFps(draft.cameraFps))})', 'Automatic (${derivedHostFps(draft.cameraFps)})'),
                for (final v in kHostCameraFps) v: appNumber(v),
              },
              (v) => onChanged((v ?? 0) == 0 ? draft.copyWith(autoHostFps: true) : draft.copyWith(cameraFpsHost: v)),
              help: saved.cameraFpsHost != null && recommended.cameraFpsHost == null
                  ? t('«الرجوع إلى المستحسن» يعيده تلقائيًا', '"Reset to recommended" makes it automatic again')
                  : null),
        ]),
        SupSwitchRow(
          title: t('الكاميرات مغلقة عند الدخول', 'Students join with the camera off'),
          subtitle: t('يشغّل الطالب كاميرته بنفسه', 'A student turns theirs on'),
          value: draft.participantsCameraDefaultOff,
          badges: _recBadge(draft.participantsCameraDefaultOff, recommended.participantsCameraDefaultOff),
          onChanged: (v) => onChanged(draft.copyWith(participantsCameraDefaultOff: v)),
        ),
        SupSwitchRow(
          title: t('إيقاف الفيديو غير الظاهر', 'Pause video nobody sees'),
          subtitle: t('كاميرا خارج الشاشة لا يُحمَّل فيديوها', 'A camera out of view stops downloading'),
          value: draft.pauseHiddenVideo,
          last: true,
          badges: _recBadge(draft.pauseHiddenVideo, recommended.pauseHiddenVideo),
          onChanged: (v) => onChanged(draft.copyWith(pauseHiddenVideo: v)),
        ),
      ]);

  Widget _screenSection() {
    final rates = {
      for (var v = kScreenBitrateMin; v <= kScreenBitrateMax; v += kScreenBitrateStep * 2) v,
      draft.screenBitrateKbps,
    }.toList()
      ..sort();
    final frames = {5, 10, 15, 20, 24, 30, draft.screenFpsMax}.toList()..sort();
    return SupPanel(title: t('مشاركة الشاشة والصوت', 'Screen share and audio'), gap: AppSpace.xs, children: [
      _fields([
        if (draft.screenMax != null)
          _pick<String>('screen_max', t('جودة الشاشة', 'Screen quality'), draft.screenMax, {for (final v in kScreenCaps) v: v},
              (v) => onChanged(draft.copyWith(screenMax: v))),
        _pick<int>('screen_fps', t('إطارات الشاشة', 'Screen frames'), draft.screenFpsMax, {for (final v in frames) v: appNumber(v)},
            (v) => onChanged(draft.copyWith(screenFpsMax: v)),
            help: _recHint(appNumber(draft.screenFpsMax), appNumber(recommended.screenFpsMax))),
        if (draft.audioKbps != null)
          _pick<int>('audio_kbps', t('جودة الصوت', 'Voice quality'), draft.audioKbps,
              {for (final v in kAudioKbps) v: t('${appNumber(v)} كيلوبت', '$v kbit/s')}, (v) => onChanged(draft.copyWith(audioKbps: v))),
        _pick<int>('screen_rate', t('سرعة الشاشة، بحد أقصى', 'Screen speed, at most'), draft.screenBitrateKbps,
            {for (final v in rates) v: mbitText(v)}, (v) => onChanged(draft.copyWith(screenBitrateKbps: v)),
            help: _recHint(mbitText(draft.screenBitrateKbps), mbitText(recommended.screenBitrateKbps))),
      ]),
      if (draft.noiseSuppression != null)
        SupSwitchRow(
          title: t('تنقية الضوضاء', 'Noise suppression'),
          subtitle: t('تخفف صوت المكيف والشارع', 'Softens fans and the street'),
          value: draft.noiseSuppression!,
          onChanged: (v) => onChanged(draft.copyWith(noiseSuppression: v)),
        ),
      SupSwitchRow(
        title: t('لا إرسال أثناء الصمت', 'Send nothing during silence'),
        subtitle: t('الميكروفون المفتوح في الصمت لا يرسل شيئًا يُذكر', 'An open microphone in silence sends almost nothing'),
        value: draft.audioDtx,
        badges: _recBadge(draft.audioDtx, recommended.audioDtx),
        onChanged: (v) => onChanged(draft.copyWith(audioDtx: v)),
      ),
      SupSwitchRow(
        title: t('صوت احتياطي', 'Backup audio'),
        subtitle: t('يخفي تقطع الشبكة مقابل نحو ${appNumber(30)} كيلوبت', 'Hides network gaps for about 30 kbit/s'),
        value: draft.audioRed,
        last: true,
        badges: _recBadge(draft.audioRed, recommended.audioRed),
        onChanged: (v) => onChanged(draft.copyWith(audioRed: v)),
      ),
    ]);
  }

  Widget _recordingSection() {
    final server = draft.recordingMode == 'server';
    final unset = !stored.contains('recording_mode') && draft.recordingMode == saved.recordingMode;
    return SupPanel(title: t('التسجيل', 'Recording'), gap: AppSpace.xs, children: [
      _fields(columns: 3, [
        _pick<String>(
          'rec_mode',
          t('طريقة التسجيل', 'How classes are recorded'),
          draft.recordingMode,
          {
            'server': t('من الخادم (أخف على المعلم)', 'On the server (lighter for the teacher)'),
            'client': t('على جهاز المعلم', "On the teacher's device"),
          },
          (v) => onChanged(draft.copyWith(recordingMode: v)),
          help: unset && envRecordingMode != null
              ? t('لم يُختر بعد: يُطبَّق إعداد الخادم (${envRecordingMode == 'client' ? 'جهاز المعلم' : 'الخادم'}).',
                  'Not chosen yet: the server\'s default applies (${envRecordingMode == 'client' ? "the teacher's device" : 'the server'}).')
              : server
                  ? t('جهاز المعلم لا يفعل شيئًا إضافيًا.', "The teacher's device does nothing extra.")
                  : t('الجهاز يسجّل ويرفع، فيستهلك بطارية ورفعًا أكثر.', 'The device records and uploads: more battery and upload.'),
        ),
        if (server) ...[
          _pick<String>(
            'rec_engine',
            t('ما الذي يُسجَّل', 'What is recorded'),
            draft.serverRecordingEngine,
            {
              'composite': t('الغرفة كاملة', 'The whole room'),
              'media': t('شاشة المعلم فقط', "The teacher's screen only"),
            },
            (v) => onChanged(draft.copyWith(serverRecordingEngine: v)),
            help: draft.serverRecordingEngine == 'media'
                ? t('أوضح شرائح بنصف المعالج تقريبًا، والفيديو أسود حين لا يشارك المعلم شيئًا.',
                    'The sharpest slides at about half the CPU; the video is black while nothing is shared.')
                : t('الشاشة المشتركة، أو الكاميرات حين لا يشارك أحد، وكل الأصوات.',
                    'The shared screen, or the cameras when nothing is shared, and every voice.'),
          ),
          _pick<String>(
            'rec_tiers',
            t('نسخ التسجيل', 'Recorded copies'),
            draft.serverRecordingTiers,
            {
              'single': t('نسخة واحدة 1080p', 'One 1080p copy'),
              'all': t('كل الجودات', 'Every quality'),
            },
            (v) => onChanged(draft.copyWith(serverRecordingTiers: v)),
            help: draft.serverRecordingTiers == 'all'
                ? t('حتى ${appNumber(6)} مهام تسجيل لكل حصة.', 'Up to 6 recording jobs per class.')
                : t('مهمة تسجيل واحدة لكل حصة، بكل الأصوات.', 'One recording job per class, every voice in it.'),
          ),
        ],
      ]),
      if (server)
        _Help(t(
            'معالج الخادم لكل حصة مسجّلة: الغرفة كاملة نحو ${appNumber(1.5, decimals: 1)} نواة، وشاشة المعلم فقط نحو ${appNumber(.8, decimals: 1)}.',
            "Server CPU per recorded class: the whole room about 1.5 cores, the teacher's screen only about 0.8.")),
    ]);
  }
}

/// A line under a picker, pulled into the field's bottom room.
class _Help extends StatelessWidget {
  const _Help(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: Transform.translate(
          offset: const Offset(0, -AppSpace.xxs),
          child: Text(text, style: AppType.meta(context)),
        ),
      );
}

/// "2.0 ميجابت" / "2.0 Mb/s": a rate with its unit in the reading order of the app's language.
/// [mbps] in the app's digits ("٤٫٥").
String _mbit(int kbps) => appNumber(double.parse(mbps(kbps)), decimals: 2);

String mbitText(int kbps) => t('${_mbit(kbps)} ميجابت', '${mbps(kbps)} Mb/s');

String? _recHint(String value, String rec) => value == rec ? null : t('المستحسن: $rec', 'Recommended: $rec');

List<Widget> _recBadge(bool value, bool rec) =>
    value == rec ? const [] : [SupTag(rec ? t('المستحسن: مفعّل', 'Recommended: on') : t('المستحسن: متوقف', 'Recommended: off'))];

// ── Usage card ───────────────────────────────────────────────────────────────

/// "What one class uses": four glass figures and the share of each stream in what a viewer downloads, live with the
/// draft.
class LiveUsageCard extends StatelessWidget {
  const LiveUsageCard({super.key, required this.draft, required this.recommended});

  final LiveSettingsDraft draft;
  final LiveSettingsDraft recommended;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = estimateBandwidth(draft);
    final away = draft.differencesFrom(recommended);
    final parts = <(String, int, Color)>[
      (t('كاميرا المعلم', "Teacher's camera"), b.teacherCameraKbps, c.kit.warn.color),
      (t('الشاشة المشتركة', 'Shared screen'), b.screenKbps, c.kit.accent(AppAccent.sky).color),
      (t('كاميرات الطلاب', "Students' cameras"), b.studentTilesKbps, c.kit.accent(AppAccent.grape).color),
      (t('الصوت', 'Audio'), b.audioKbps, c.kit.ok.color),
    ];
    String rate(int kbps) => _mbit(kbps);
    final mbit = t('ميجابت', 'Mb/s');
    final hour = b.perViewerHourMb;
    final figures = [
      _Figure(rate(b.perViewerWithShareKbps), mbit, t('تحميل لكل طالب', 'Download per student')),
      _Figure(rate(b.teacherUploadKbps), mbit, t('رفع المعلم', "Teacher's upload")),
      _Figure(hour >= 1000 ? appNumber(hour / 1000, decimals: 1) : appNumber(hour), hour >= 1000 ? t('جيجا', 'GB') : t('ميجا', 'MB'),
          t('لكل ساعة للطالب', 'Per hour, per student')),
      _Figure(rate(b.weakNetworkFloorKbps), mbit, t('حد الشبكة الضعيفة', 'Weak network floor')),
    ];
    return SupDarkPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(t('كم تستهلك الحصة الواحدة', 'What one class uses'),
                style: AppType.section(context).copyWith(color: c.onHero), maxLines: 2),
          ),
          AppSpace.gapSm,
          Flexible(
            child: SupTag(
              away == 0
                  ? t('المستحسن', 'Recommended')
                  : away <= 2
                      ? t('قريب من المستحسن', 'Close to recommended')
                      : t('${appNumber(away)} اختلافات عن المستحسن', '$away away from recommended'),
              tone: away <= 2 ? c.kit.ok : c.kit.warn,
            ),
          ),
        ]),
        AppSpace.gapSm,
        LayoutBuilder(builder: (context, box) {
          final per = box.maxWidth >= AppWidth.strip ? 4 : 2;
          return Column(children: [
            for (var i = 0; i < figures.length; i += per) ...[
              if (i > 0) AppSpace.gapSm,
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var j = i; j < i + per; j++) ...[if (j > i) AppSpace.gapSm, Expanded(child: figures[j])],
                ]),
              ),
            ],
          ]);
        }),
        AppSpace.gapSm,
        _StackedBar(parts: [for (final p in parts) (p.$2, p.$3)]),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, children: [
          for (final p in parts)
            if (p.$2 > 0)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                    width: AppSpace.sm - AppSpace.hair,
                    height: AppSpace.sm - AppSpace.hair,
                    decoration: BoxDecoration(color: p.$3, borderRadius: BorderRadius.circular(AppSpace.hair + 1))),
                const SizedBox(width: AppSpace.xxs + AppSpace.hair),
                Flexible(child: Text('${p.$1} ${rate(p.$2)}', style: AppType.meta(context).copyWith(color: c.onHeroMuted))),
              ]),
        ]),
        AppSpace.gapXs,
        Text(
          t('حصة فيها ${appNumber(kPreviewStudents)} طالبًا، ${appNumber(b.camerasOn)} كاميرا مفتوحة، يظهر منها ${appNumber(b.studentTiles)} على الشاشة.',
              'A class of $kPreviewStudents students, ${b.camerasOn} cameras on, ${b.studentTiles} of them on screen.'),
          style: AppType.meta(context).copyWith(color: c.onHeroMuted),
        ),
      ]),
    );
  }
}

/// A glass tile: the number, its small unit, the label under.
class _Figure extends StatelessWidget {
  const _Figure(this.value, this.unit, this.label);

  final String value, unit, label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '$label: $value $unit',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.hair, vertical: AppSpace.sm),
        decoration: BoxDecoration(
          color: c.heroGlass,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text.rich(TextSpan(children: [
              TextSpan(text: value, style: AppType.figure(context).copyWith(color: c.onHero)),
              TextSpan(text: ' $unit', style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
            ])),
          ),
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
        ]),
      ),
    );
  }
}

/// A share of one viewer's download, part by part; the parts glide when a setting moves them.
class _StackedBar extends StatelessWidget {
  const _StackedBar({required this.parts});

  final List<(int, Color)> parts;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = parts.fold<int>(0, (a, p) => a + p.$1);
    final motion = AppMotion.of(context);
    return Container(
      height: AppSpace.md,
      decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, box) => Row(children: [
          for (final p in parts)
            if (p.$1 > 0)
              AnimatedContainer(
                duration: motion.base,
                curve: AppEase.out,
                width: box.maxWidth * p.$1 / (total == 0 ? 1 : total),
                color: p.$2,
              ),
        ]),
      ),
    );
  }
}

/// Owns the section keys of the jump list and scrolls a section into view.
class _JumpScope extends StatefulWidget {
  const _JumpScope({required this.count, required this.builder});

  final int count;
  final Widget Function(BuildContext, List<GlobalKey>, void Function(int), int) builder;

  @override
  State<_JumpScope> createState() => _JumpScopeState();
}

class _JumpScopeState extends State<_JumpScope> {
  late final List<GlobalKey> _keys = List.generate(widget.count, (_) => GlobalKey());
  int _at = 0;

  void _jump(int i) {
    setState(() => _at = i);
    final ctx = _keys[i].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx, duration: AppMotion.of(context).base, curve: Curves.easeOutCubic, alignment: 0.02);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _keys, _jump, _at);
}
