// The exam hall's settings as the three settings screens edit them (PROCTOR_PLAN §2.4, §3.3, §8):
// the super admin's defaults + limits, an organization's tightening of the limits, and one exam's options.
//
// Pure: no widgets, no network. [ProctorOptions] is the "proctoring options" object (the same shape the engine freezes
// into `attempt.proctoring`); [ProctorLimits] is what a teacher may do (`teacher_can_change`, forced keys, the leave and
// look ranges, `allow_lock`, `allow_evidence_photos`, `evidence_retention_days`); [ProctorPolicyPart] is the
// `proctoring: {defaults, limits}` part of `GET /exam-policy`. A server without it reads as the all-off fallback.
library;

import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap, t;
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';

/// The presets, in the order of the cards.
const kProctorPresets = ['off', 'standard', 'strict'];

/// Option keys a limit can force on (`limits.forced`).
const kProctorForceable = ['device_check', 'camera_required', 'mic_required', 'fullscreen', 'leave', 'look', 'audio', 'evidence_photos'];

/// Days the evidence photos are kept unless the platform says otherwise (the owner's decision, plan §8).
const kProctorRetentionDays = 60;

double _n(dynamic v, double d) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? d;
int _i(dynamic v, int d) => _n(v, d.toDouble()).round();

String _cons(ProctorConsequence c) => c.name;

/// One exam's hall options (§2.4). Immutable; [copyWith] returns the edited one.
class ProctorOptions {
  const ProctorOptions({
    this.preset = 'off',
    this.deviceCheck = false,
    this.cameraRequired = false,
    this.micRequired = false,
    this.fullscreen = false,
    this.leave = const ProctorLeave(),
    this.look = const ProctorLook(),
    this.audio = const ProctorAudio(),
    this.evidence = const ProctorEvidence(),
    this.warnEach = false,
  });

  static const off = ProctorOptions();

  final String preset;
  final bool deviceCheck, cameraRequired, micRequired, fullscreen, warnEach;
  final ProctorLeave leave;
  final ProctorLook look;
  final ProctorAudio audio;
  final ProctorEvidence evidence;

  /// The options of a preset (the same values the server expands): standard = device check + leave + full screen,
  /// strict = standard + camera, microphone, look-away, audio and photos.
  factory ProctorOptions.preset(String name) {
    if (name != 'standard' && name != 'strict') return off;
    final strict = name == 'strict';
    return ProctorOptions(
      preset: name,
      deviceCheck: true,
      fullscreen: true,
      warnEach: true,
      cameraRequired: strict,
      micRequired: strict,
      leave: const ProctorLeave(enabled: true),
      look: ProctorLook(enabled: strict),
      audio: ProctorAudio(enabled: strict),
      evidence: ProctorEvidence(photos: strict),
    );
  }

  factory ProctorOptions.fromJson(dynamic json) {
    if (json is! Map || json.isEmpty) return off;
    final c = ProctorConfig.fromJson(json);
    return ProctorOptions(
      preset: c.preset,
      deviceCheck: c.deviceCheck,
      cameraRequired: c.cameraRequired,
      micRequired: c.micRequired,
      fullscreen: c.fullscreen,
      leave: c.leave,
      look: c.look,
      audio: c.audio,
      evidence: c.evidence,
      warnEach: c.warnEach,
    );
  }

  /// The full object (what the admin's `defaults` carries).
  Map<String, dynamic> toJson() => {
        'preset': preset,
        'device_check': deviceCheck,
        'camera_required': cameraRequired,
        'mic_required': micRequired,
        'fullscreen': fullscreen,
        'leave': {'enabled': leave.enabled, 'seconds': leave.seconds, 'consequence': _cons(leave.consequence)},
        'look': {
          'enabled': look.enabled,
          'seconds': look.seconds,
          'max': look.max,
          'consequence': _cons(look.consequence),
          'no_face_seconds': look.noFaceSeconds,
          'sensitivity': look.sensitivity,
        },
        'audio': {'enabled': audio.enabled, 'sustain_seconds': audio.sustainSeconds, 'max': audio.max, 'consequence': _cons(audio.consequence)},
        'evidence': {'photos': evidence.photos, 'max_photos': evidence.maxPhotos},
        'warn_each': warnEach,
      };

  /// What a PUT sends: just `{preset}` while the options still equal that preset (the server expands it), else the whole
  /// object marked `custom`.
  Map<String, dynamic> toBody() {
    if (kProctorPresets.contains(preset) && _same(ProctorOptions.preset(preset))) return {'preset': preset};
    return {...toJson(), 'preset': 'custom'};
  }

  bool _same(ProctorOptions o) => '${toJson()}' == '${o.toJson()}';

  /// `a == b` for the "changed?" checks.
  bool sameAs(ProctorOptions o) => _same(o);

  ProctorOptions copyWith({
    bool? deviceCheck,
    bool? cameraRequired,
    bool? micRequired,
    bool? fullscreen,
    bool? warnEach,
    ProctorLeave? leave,
    ProctorLook? look,
    ProctorAudio? audio,
    ProctorEvidence? evidence,
  }) =>
      ProctorOptions(
        preset: 'custom',
        deviceCheck: deviceCheck ?? this.deviceCheck,
        cameraRequired: cameraRequired ?? this.cameraRequired,
        micRequired: micRequired ?? this.micRequired,
        fullscreen: fullscreen ?? this.fullscreen,
        warnEach: warnEach ?? this.warnEach,
        leave: leave ?? this.leave,
        look: look ?? this.look,
        audio: audio ?? this.audio,
        evidence: evidence ?? this.evidence,
      );

  /// A rule is on or its sensor is: the sitting is supervised at all.
  bool get any => deviceCheck || cameraRequired || micRequired || fullscreen || leave.enabled || look.enabled || audio.enabled;

  /// The options pulled inside [l] (the same pull the server does): forced keys on, ranges clamped, no lock, no photos.
  ProctorOptions clamp(ProctorLimits l) {
    ProctorConsequence cons(ProctorConsequence c) => !l.allowLock && c == ProctorConsequence.lock ? ProctorConsequence.flag : c;
    final forced = l.forced;
    final photos = (evidence.photos || forced.contains('evidence_photos')) && l.allowEvidencePhotos;
    final out = ProctorOptions(
      preset: preset,
      deviceCheck: deviceCheck || forced.contains('device_check'),
      cameraRequired: cameraRequired || forced.contains('camera_required'),
      micRequired: micRequired || forced.contains('mic_required'),
      fullscreen: fullscreen || forced.contains('fullscreen'),
      warnEach: warnEach,
      leave: ProctorLeave(
        enabled: leave.enabled || forced.contains('leave'),
        seconds: leave.seconds.clamp(l.leaveMin, l.leaveMax),
        consequence: cons(leave.consequence),
      ),
      look: ProctorLook(
        enabled: look.enabled || forced.contains('look'),
        seconds: look.seconds,
        max: look.max.clamp(l.lookMin, l.lookMax),
        consequence: cons(look.consequence),
        noFaceSeconds: look.noFaceSeconds,
        sensitivity: look.sensitivity,
      ),
      audio: ProctorAudio(
        enabled: audio.enabled || forced.contains('audio'),
        sustainSeconds: audio.sustainSeconds,
        max: audio.max,
        consequence: cons(audio.consequence),
      ),
      evidence: ProctorEvidence(photos: photos, maxPhotos: evidence.maxPhotos),
    );
    return out._same(this) ? this : ProctorOptions._relabel(out, preset == 'off' ? 'off' : 'custom');
  }

  static ProctorOptions _relabel(ProctorOptions o, String preset) => ProctorOptions(
        preset: preset,
        deviceCheck: o.deviceCheck,
        cameraRequired: o.cameraRequired,
        micRequired: o.micRequired,
        fullscreen: o.fullscreen,
        warnEach: o.warnEach,
        leave: o.leave,
        look: o.look,
        audio: o.audio,
        evidence: o.evidence,
      );

  /// Which option keys of [forced] this exam has switched off (a forced key must stay on).
  List<String> missingForced(Set<String> forced) => [
        for (final k in forced)
          if (!switch (k) {
            'device_check' => deviceCheck,
            'camera_required' => cameraRequired,
            'mic_required' => micRequired,
            'fullscreen' => fullscreen,
            'leave' => leave.enabled,
            'look' => look.enabled,
            'audio' => audio.enabled,
            'evidence_photos' => evidence.photos,
            _ => true,
          })
            k,
      ];
}

/// What a teacher may do, as the platform (and an organization, tighter) set it.
class ProctorLimits {
  const ProctorLimits({
    this.teacherCanChange = true,
    this.forced = const {},
    this.leaveMin = 5,
    this.leaveMax = 60,
    this.lookMin = 1,
    this.lookMax = 10,
    this.allowLock = true,
    this.allowEvidencePhotos = true,
    this.retentionDays = kProctorRetentionDays,
  });

  static const fallback = ProctorLimits();

  final bool teacherCanChange, allowLock, allowEvidencePhotos;
  final Set<String> forced;
  final int leaveMin, leaveMax, lookMin, lookMax, retentionDays;

  factory ProctorLimits.fromJson(dynamic json) {
    final m = asMap(json);
    const f = fallback;
    return ProctorLimits(
      teacherCanChange: m['teacher_can_change'] != false,
      forced: {
        if (m['forced'] is List)
          for (final k in m['forced'] as List)
            if (kProctorForceable.contains('$k')) '$k',
      },
      leaveMin: _i(m['leave_seconds_min'], f.leaveMin),
      leaveMax: _i(m['leave_seconds_max'], f.leaveMax),
      lookMin: _i(m['look_max_min'], f.lookMin),
      lookMax: _i(m['look_max_max'], f.lookMax),
      allowLock: m['allow_lock'] != false,
      allowEvidencePhotos: m['allow_evidence_photos'] != false,
      retentionDays: _i(m['evidence_retention_days'], f.retentionDays),
    );
  }

  Map<String, dynamic> toJson() => {
        'teacher_can_change': teacherCanChange,
        'forced': [for (final k in kProctorForceable) if (forced.contains(k)) k],
        'leave_seconds_min': leaveMin,
        'leave_seconds_max': leaveMax,
        'look_max_min': lookMin,
        'look_max_max': lookMax,
        'allow_lock': allowLock,
        'allow_evidence_photos': allowEvidencePhotos,
        'evidence_retention_days': retentionDays,
      };

  /// An organization's PUT: only the keys it made tighter than the [platform]; the rest follow the platform (the server
  /// refuses a looser value, 422 `policy_looser_than_platform`).
  Map<String, dynamic> tighterThan(ProctorLimits platform) {
    final mine = toJson(), theirs = platform.toJson();
    return {for (final e in mine.entries) if ('${e.value}' != '${theirs[e.key]}') e.key: e.value};
  }

  ProctorLimits copyWith({
    bool? teacherCanChange,
    Set<String>? forced,
    int? leaveMin,
    int? leaveMax,
    int? lookMin,
    int? lookMax,
    bool? allowLock,
    bool? allowEvidencePhotos,
    int? retentionDays,
  }) =>
      ProctorLimits(
        teacherCanChange: teacherCanChange ?? this.teacherCanChange,
        forced: forced ?? this.forced,
        leaveMin: leaveMin ?? this.leaveMin,
        leaveMax: leaveMax ?? this.leaveMax,
        lookMin: lookMin ?? this.lookMin,
        lookMax: lookMax ?? this.lookMax,
        allowLock: allowLock ?? this.allowLock,
        allowEvidencePhotos: allowEvidencePhotos ?? this.allowEvidencePhotos,
        retentionDays: retentionDays ?? this.retentionDays,
      );

  /// One line saying the teacher's room, for under the exam form.
  String get summary {
    if (!teacherCanChange) return t('تحدد المنصة أو مؤسستك إعدادات القاعة ولا يمكن تغييرها', 'The platform or your organization sets the exam hall and it cannot be changed');
    return t('مهلة الخروج من $leaveMin إلى $leaveMax ثانية · الالتفات من $lookMin إلى $lookMax مرات',
        'Leave time $leaveMin to $leaveMax seconds · look-aways $lookMin to $lookMax');
  }
}

/// `GET /exam-policy` → `proctoring`: the defaults a new exam starts with and the limits.
class ProctorPolicyPart {
  const ProctorPolicyPart({this.defaults = ProctorOptions.off, this.limits = ProctorLimits.fallback});

  static const fallback = ProctorPolicyPart();

  final ProctorOptions defaults;
  final ProctorLimits limits;

  factory ProctorPolicyPart.fromJson(dynamic json) {
    if (json is! Map) return fallback;
    final m = asMap(json);
    return ProctorPolicyPart(defaults: ProctorOptions.fromJson(m['defaults']), limits: ProctorLimits.fromJson(m['limits']));
  }

  /// The admin PUT's `proctoring`.
  Map<String, dynamic> toJson() => {'defaults': defaults.toBody(), 'limits': limits.toJson()};

  ProctorPolicyPart copyWith({ProctorOptions? defaults, ProctorLimits? limits}) =>
      ProctorPolicyPart(defaults: defaults ?? this.defaults, limits: limits ?? this.limits);

  /// A new limit pulls the defaults inside it, so the page never saves a default the server refuses.
  ProctorPolicyPart fit() => ProctorPolicyPart(defaults: defaults.clamp(limits), limits: limits);
}

/// The preset's name and its one plain line.
String proctorPresetName(String p) => switch (p) {
      'standard' => t('عادي', 'Standard'),
      'strict' => t('صارم', 'Strict'),
      'custom' => t('مخصص', 'Custom'),
      _ => t('بلا مراقبة', 'Off'),
    };

String proctorPresetLine(String p) => switch (p) {
      'standard' => t('فحص الجهاز، ومهلة للخروج من صفحة الاختبار قبل القفل، وملء الشاشة على الويب',
          'A device check, a time to leave the exam page before it locks, and full screen on the web'),
      'strict' => t('كل ما في العادي مع الكاميرا والميكروفون وكشف الالتفات والصوت وصور الأدلة',
          'Everything in Standard plus camera, microphone, look-away and voice detection, and evidence photos'),
      _ => t('لا مراقبة، ويعمل الاختبار كما كان', 'No supervision; the exam works as it always did'),
    };

String proctorConsequenceName(ProctorConsequence c) => switch (c) {
      ProctorConsequence.lock => t('قفل الاختبار', 'Lock the exam'),
      ProctorConsequence.flag => t('تعليم للمراجعة', 'Flag for review'),
      ProctorConsequence.warn => t('تحذير فقط', 'Warn only'),
    };

String proctorForcedName(String k) => switch (k) {
      'device_check' => t('فحص الجهاز', 'Device check'),
      'camera_required' => t('الكاميرا', 'Camera'),
      'mic_required' => t('الميكروفون', 'Microphone'),
      'fullscreen' => t('ملء الشاشة', 'Full screen'),
      'leave' => t('منع الخروج', 'Leave rule'),
      'look' => t('كشف الالتفات', 'Look-away'),
      'audio' => t('كشف الصوت', 'Voice detection'),
      _ => t('صور الأدلة', 'Evidence photos'),
    };

/// The engine's / server's 422 codes of the hall settings, in words (null for any other code).
String? proctorPolicyCodeText(String? code) => switch (code) {
      'policy_proctoring_locked' => t('المنصة أو مؤسستك تمنع تغيير إعدادات القاعة', 'The platform or your organization does not let you change the exam hall'),
      'policy_proctoring_range' => t('قيمة خارج الحدود المسموحة', 'A value is outside the allowed range'),
      'policy_proctoring_forced' => t('خيار تفرضه المنصة يجب أن يبقى مفعّلًا', 'An option the platform requires must stay on'),
      'policy_default_outside_limit' => t('قيمة افتراضية خارج حدود القاعة', 'A default is outside the exam hall limits'),
      'policy_looser_than_platform' => t('لا يمكن لمؤسستك تخفيف حدود المنصة', 'Your organization can only tighten the platform limits'),
      _ => null,
    };
