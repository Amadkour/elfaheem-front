// The hall's device check ahead of the exam, loaded on its first tap (stu_exam_open.dart).
library;

import 'dart:async' show unawaited;

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/features/exams/proctor/companion/exam_companion_link.dart' show ExamCompanionSession;
import 'package:flutter_education_app/features/exams/proctor/device_check.dart' show DeviceCheckPass;
import 'package:flutter_education_app/features/exams/proctor/device_check_screen.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart' show ProctorBrief;

/// True: the check passed. A phone paired during it is let go: the sitting pairs its own.
Future<bool> runStudentDeviceCheck(BuildContext context, {required int examId, required ProctorBrief brief}) async {
  final pass = await DeviceCheckScreen.open(context, examId: examId, brief: brief);
  final phone = pass is DeviceCheckPass ? pass.companion : null;
  if (phone is ExamCompanionSession) unawaited(phone.end().whenComplete(phone.dispose));
  return pass != null;
}
