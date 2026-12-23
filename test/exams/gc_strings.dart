// The Grade Cam screens read their text from assets/translation.json (gc_* keys): the tests that check that text
// load it once. setUpAll in a main() runs before that file's tests. The phone link's words (gc_link_*, D-2866) are in
// the student round's sidecar until the lead merges it into translation.json; they are read from there while it exists.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void gcLoadStrings() {
  setUpAll(() {
    final all = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    final sidecar = File('tool/sr_strings/sr-gradecam.json');
    if (sidecar.existsSync()) {
      (jsonDecode(sidecar.readAsStringSync()) as Map<String, dynamic>).forEach((k, v) => all.putIfAbsent(k, () => v));
    }
    translation = all;
  });
  tearDownAll(() => translation = {});
}
