// The phone's microphone level outside the browser (plan §4.5): LiveKit's speaking level of the phone participant.
library;

import 'package:flutter_education_app/features/exams/proctor/companion/companion_camera.dart' show CompanionFeed, CompanionMedia;
import 'package:flutter_education_app/features/exams/proctor/companion/companion_mic.dart';

CompanionLevelMeter createCompanionLevelMeter(CompanionFeed feed) => _LevelMeter(feed);

class _LevelMeter implements CompanionLevelMeter {
  _LevelMeter(this.feed);
  final CompanionFeed feed;

  @override
  Future<void> attach(CompanionMedia media) async {}

  @override
  double? readDb() => audioLevelDb(feed.audioLevel);

  @override
  Future<void> dispose() async {}
}
