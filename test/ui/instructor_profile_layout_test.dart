// The instructor's page (Stu2Teachers profile look): the layout harness over the screen with a teacher that has
// a long name and no photo, a teacher with no profile block, and the narrow / wide splits.
import 'package:flutter_education_app/features/auth/teacher_document_provider.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/profile/course_instractor_profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'layout_harness.dart';

TeacherProfileData teacher({bool profile = true, String name = 'الأستاذة أميرة عبد الرحمن جمعة عبد المقصود'}) =>
    TeacherProfileData.fromJson({
      'id': 7,
      'name': name,
      'is_verified': true,
      'created_at': '2026-11-01T10:00:00',
      if (profile)
        'teacher_profile': {
          'id': 1,
          'user_id': 7,
          'created_at': '2026-11-01T10:00:00',
          'experience_years': 9,
          'payment_type': 'paid',
          'teaching_type': 'both',
          'about': 'x' * 300,
          'specialization': {'id': 1, 'name_ar': 'الرياضيات', 'name_en': 'Maths'},
        },
    });

void main() {
  for (final profile in [true, false]) {
    testWidgets('no layout errors (profile: $profile)', (t) async {
      await expectNoLayoutErrors(
        t,
        () => ChangeNotifierProvider(create: (_) => TeacherDocumentProvider(), child: InstructorProfileScreen(teacher: teacher(profile: profile))),
        scaffold: false,
      );
    });
  }
}
