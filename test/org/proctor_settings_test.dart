import 'package:flutter_education_app/features/exams/exam_policy.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('presets expand and a plain preset body is just the name', () {
    expect(ProctorOptions.preset('off').any, false);
    final s = ProctorOptions.preset('standard');
    expect(s.deviceCheck && s.leave.enabled && !s.cameraRequired, true);
    final x = ProctorOptions.preset('strict');
    expect(x.cameraRequired && x.look.enabled && x.audio.enabled && x.evidence.photos, true);
    expect(s.toBody(), {'preset': 'standard'});
  });

  test('an edit on a preset becomes custom with the full body', () {
    final c = ProctorOptions.preset('standard').copyWith(fullscreen: false);
    expect(c.preset, 'custom');
    final b = c.toBody();
    expect(b['preset'], 'custom');
    expect(b['fullscreen'], false);
    expect(ProctorOptions.fromJson(b).sameAs(c), true);
  });

  test('clamp: forced keys on, ranges, no lock, no photos', () {
    const l = ProctorLimits(forced: {'camera_required', 'look'}, leaveMin: 10, leaveMax: 20, allowLock: false, allowEvidencePhotos: false);
    final o = ProctorOptions.preset('strict').copyWith().clamp(l);
    expect(o.cameraRequired && o.look.enabled, true);
    expect(o.leave.seconds, 10);
    expect(o.leave.consequence.name, 'flag');
    expect(o.evidence.photos, false);
    expect(ProctorOptions.off.clamp(l).missingForced(l.forced), isEmpty);
    expect(ProctorOptions.off.missingForced(l.forced), ['camera_required', 'look']);
  });

  test('limits round trip and an organization sends only what it tightened', () {
    final plat = ProctorLimits.fromJson({'leave_seconds_max': 60, 'forced': ['leave']});
    expect(ProctorLimits.fromJson(plat.toJson()).toJson(), plat.toJson());
    final org = plat.copyWith(leaveMax: 30, allowLock: false);
    expect(org.tighterThan(plat), {'leave_seconds_max': 30, 'allow_lock': false});
  });

  test('policy parses proctoring and falls back without it', () {
    expect(ExamPolicy.fromJson({}).proctor.defaults.any, false);
    final p = ExamPolicy.fromJson({
      'proctoring': {'defaults': {'preset': 'standard', 'device_check': true}, 'limits': {'teacher_can_change': false, 'evidence_retention_days': 60}}
    });
    expect(p.proctor.defaults.deviceCheck, true);
    expect(p.proctor.limits.teacherCanChange, false);
    expect(p.proctor.limits.retentionDays, 60);
  });
}
