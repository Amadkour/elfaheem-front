// Loads the app's real words (`assets/translation.json`, where the exams redesign's strings live) into `translation`,
// so workspace tests lay out and read them. Call it in `setUpAll`.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';

void loadXwSidecars() => translation = Map<String, dynamic>.of(translation)
  ..addAll(jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
