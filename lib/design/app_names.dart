// lib/design/app_names.dart
//
// A person's name without the title before it, for an avatar's letter: "أ. ماجد الشهري" → "ماجد الشهري" (م), "Dr. Mona"
// → "Mona" (M). Every avatar initial goes through it: `name.withoutTitle.characters.first`.
library;

/// One title at the start of a name. A short Arabic title needs its dot or a space after it, so "أحمد" keeps its alef; a
/// Latin letter with a dot ("A. Hamdy") is an initial, not a title.
final RegExp _title = RegExp(
  r'^(?:(?:أ\s*\.\s*د|أ\s*\.\s*م|أ|د|م)(?:\s*\.\s*|\s+)'
  r'|(?:ال)?(?:[أا]ستاذة?|دكتورة?|مهندسة?)\s+|(?:المعلمة?|الشيخة?)\s+'
  r'|(?:mrs|mr|ms|miss|dr|prof|eng|sheikh)(?:\s*\.\s*|\s+))',
  caseSensitive: false,
);

extension PersonNameText on String {
  /// The trimmed name past its titles; a name that is only a title stays as it is (never empty for a non-empty name).
  String get withoutTitle {
    var s = trim();
    while (true) {
      final rest = s.replaceFirst(_title, '');
      if (rest.isEmpty || rest == s) return s;
      s = rest;
    }
  }
}
