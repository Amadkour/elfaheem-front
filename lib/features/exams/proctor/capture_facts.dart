// lib/features/exams/proctor/capture_facts.dart
//
// What the sitting keeps, as the server promises it (`attempt.proctoring.capture`, CONTRACT §5.3), the pure part: the
// parsed facts, the one-paragraph message of the consent screen and the rows of the panel. An older engine sends no
// `capture`: then [CaptureFacts.unknown] speaks a generic text that promises nothing either way.
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

class CaptureRow {
  const CaptureRow(this.label, this.value);
  final String label;
  final String value;

  @override
  bool operator ==(Object other) => other is CaptureRow && other.label == label && other.value == value;

  @override
  int get hashCode => Object.hash(label, value);
}

String captureTriggerLabel(String trigger) => switch (trigger) {
      'start' => t('عند بدء الاختبار', 'when the exam starts'),
      'looking_away' => t('عند النظر بعيدًا', 'when you look away'),
      'no_face' => t('عند غياب الوجه', 'when no face is seen'),
      'multiple_faces' => t('عند ظهور أكثر من وجه', 'when more than one face is seen'),
      'locked' => t('عند قفل الاختبار', 'when the exam is locked'),
      _ => trigger,
    };

String captureViewerLabel(String viewer) => switch (viewer) {
      'exam_managers' => t('مسؤولو الاختبار', 'the exam managers'),
      'platform_admins' => t('مديرو المنصة', 'the platform admins'),
      _ => viewer,
    };

class CaptureFacts {
  const CaptureFacts({
    this.known = true,
    this.videoStored = false,
    this.audioStored = false,
    this.photos = false,
    this.photoTriggers = const [],
    this.maxPhotos = 0,
    this.retentionDays = 0,
    this.reviewMaxDays = 0,
    this.viewers = const [],
    this.studentCanView = false,
    this.liveView = false,
    this.cameraSource = 'device',
    this.consentVersion = 0,
  });

  /// An engine that sent no `capture`: nothing is promised.
  static const unknown = CaptureFacts(known: false);

  final bool known;
  final bool videoStored;
  final bool audioStored;
  final bool photos;
  final List<String> photoTriggers;
  final int maxPhotos;
  final int retentionDays;
  final int reviewMaxDays;
  final List<String> viewers;
  final bool studentCanView;
  final bool liveView;

  /// `device` | `companion`.
  final String cameraSource;
  final int consentVersion;

  bool get viaCompanion => cameraSource == 'companion';

  static int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
  static List<String> _l(Object? v) => v is List ? [for (final x in v) '$x'] : const [];

  /// Anything but a non-empty map is [unknown].
  factory CaptureFacts.fromJson(Object? json) {
    if (json is! Map || json.isEmpty) return unknown;
    final src = '${json['camera_source'] ?? 'device'}';
    return CaptureFacts(
      videoStored: json['video_stored'] == true,
      audioStored: json['audio_stored'] == true,
      photos: json['photos'] == true,
      photoTriggers: _l(json['photo_triggers']),
      maxPhotos: _i(json['max_photos']),
      retentionDays: _i(json['retention_days']),
      reviewMaxDays: _i(json['review_max_days']),
      viewers: _l(json['viewers']),
      studentCanView: json['student_can_view'] == true,
      liveView: json['live_view'] == true,
      cameraSource: src == 'companion' ? 'companion' : 'device',
      consentVersion: _i(json['consent_version']),
    );
  }

  String _recorded() {
    if (!videoStored && !audioStored) return t('لا يُحفظ أي فيديو ولا صوت.', 'No video and no audio are saved.');
    if (videoStored && audioStored) return t('يُحفظ فيديو وصوت.', 'Video and audio are saved.');
    return videoStored ? t('يُحفظ فيديو.', 'Video is saved.') : t('يُحفظ صوت.', 'Audio is saved.');
  }

  String _photos() {
    if (!photos) return t('لا تُحفظ صور.', 'No photos are saved.');
    final when = photoTriggers.map(captureTriggerLabel).join(t('، ', ', '));
    final head = when.isEmpty ? t('تُحفظ صور.', 'Photos are saved.') : t('تُحفظ صور $when.', 'Photos are saved $when.');
    final cap = maxPhotos > 0 ? t(' بحدّ أقصى $maxPhotos صورة.', ' At most $maxPhotos photos.') : '';
    return '$head$cap';
  }

  String _who() {
    final v = viewers.map(captureViewerLabel).join(t(' و', ' and '));
    final who = v.isEmpty ? '' : t('يطّلع عليها $v.', 'Seen by $v.');
    final own = studentCanView ? t(' ولك أن تراها.', ' You can see them too.') : t(' ولا تظهر لك.', ' You cannot see them.');
    return '$who$own';
  }

  String _keep() => retentionDays > 0 ? t('تُحذف بعد $retentionDays يومًا.', 'They are deleted after $retentionDays days.') : '';

  /// The paragraph of the consent screen and the panel.
  String message() {
    if (!known) {
      return t('لم يرسل الخادم تفاصيل ما يُحفظ في هذا الاختبار. اسأل معلّمك عمّا يُسجَّل قبل أن تبدأ.',
          'The server did not say what this exam keeps. Ask your teacher what is recorded before you start.');
    }
    final parts = [
      _recorded(),
      _photos(),
      if (photos) _who(),
      if (photos) _keep(),
      if (liveView) t('قد يراك المراقب مباشرة.', 'A proctor may watch live.') else t('لا مشاهدة مباشرة.', 'There is no live viewing.'),
      if (viaCompanion) t('الكاميرا هي كاميرا هاتفك.', 'The camera is your phone camera.'),
    ].where((s) => s.isNotEmpty);
    return parts.join(' ');
  }

  /// The panel's rows: label and value, one fact each.
  List<CaptureRow> rows() {
    if (!known) return [CaptureRow(t('ما يُحفظ', 'What is kept'), t('غير معروف', 'Unknown'))];
    String yn(bool v) => v ? t('نعم', 'Yes') : t('لا', 'No');
    return [
      CaptureRow(t('فيديو', 'Video'), yn(videoStored)),
      CaptureRow(t('صوت', 'Audio'), yn(audioStored)),
      CaptureRow(t('صور', 'Photos'), photos ? (maxPhotos > 0 ? t('حتى $maxPhotos', 'Up to $maxPhotos') : t('نعم', 'Yes')) : t('لا', 'No')),
      if (photos && photoTriggers.isNotEmpty) CaptureRow(t('تُلتقط', 'Taken'), photoTriggers.map(captureTriggerLabel).join(t('، ', ', '))),
      if (photos && retentionDays > 0) CaptureRow(t('مدة الحفظ', 'Kept for'), t('$retentionDays يومًا', '$retentionDays days')),
      if (photos && viewers.isNotEmpty) CaptureRow(t('من يراها', 'Who sees them'), viewers.map(captureViewerLabel).join(t('، ', ', '))),
      CaptureRow(t('مشاهدة مباشرة', 'Live viewing'), yn(liveView)),
      CaptureRow(t('مصدر الكاميرا', 'Camera'), viaCompanion ? t('هاتفك', 'Your phone') : t('هذا الجهاز', 'This device')),
    ];
  }
}
