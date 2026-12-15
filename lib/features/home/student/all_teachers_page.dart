// lib/features/home/student/all_teachers_page.dart — every teacher, behind the "More" card of the home's teachers
// row (home v2, round 6). The same figure card as the home, in a grid, best rated first
// (GET /api/v1/teacher/doctors).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/courses/category/subject_tiles.dart' show subjectToneKeys;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/home/student/home_market.dart';
import 'package:flutter_education_app/features/home/student/home_provider.dart' show InstructorData;
import 'package:flutter_education_app/features/profile/course_instractor_profile.dart' show InstructorProfileScreen;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

class AllTeachersPage extends StatefulWidget {
  const AllTeachersPage({super.key});

  @override
  State<AllTeachersPage> createState() => _AllTeachersPageState();
}

class _AllTeachersPageState extends State<AllTeachersPage> {
  late Future<List<InstructorData>> _load = _fetch();

  Future<List<InstructorData>> _fetch() async {
    final res = await ApiClient().get('/api/v1/teacher/doctors', queryParams: const {'page': 1, 'size': 60}, auth: !GuestState.active);
    final items = res is Map ? res['items'] : null;
    return [
      if (items is List)
        for (final x in items)
          if (x is Map<String, dynamic>) InstructorData.fromJson(x),
    ].where((x) => x.teacher != null).toList();
  }

  @override
  Widget build(BuildContext context) => BasePage(
        appBar: ScreenAppBar(title: 'hv2_teachers_all'.tr),
        child: FutureBuilder<List<InstructorData>>(
          future: _load,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const AppListSkeleton(items: 4);
            if (snap.hasError) {
              return AppEmpty(
                icon: Icons.wifi_off_rounded,
                title: ApiException.from(snap.error!).message,
                actionLabel: 'retry'.tr,
                onAction: () => setState(() => _load = _fetch()),
              );
            }
            return AllTeachersView(
              teachers: snap.data ?? const [],
              onOpen: (x) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => InstructorProfileScreen(teacher: x.teacher!))),
            );
          },
        ),
      );
}

/// The page's body, as plain values (what the layout harness tests).
class AllTeachersView extends StatelessWidget {
  const AllTeachersView({super.key, required this.teachers, required this.onOpen});

  final List<InstructorData> teachers;
  final ValueChanged<InstructorData> onOpen;

  static String _subject(InstructorData x) {
    final spec = x.teacher?.teacherProfile?.specialization;
    return spec == null ? '' : (AppConfig.lang == 'ar' ? spec.nameAr : spec.nameEn).trim();
  }

  @override
  Widget build(BuildContext context) {
    if (teachers.isEmpty) return AppEmpty(icon: Icons.school_outlined, title: 'hv2_teachers_none'.tr);
    final keys = subjectToneKeys([for (final x in teachers) _subject(x)]);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.md),
      child: AppWidthBox(
        width: AppWidth.content,
        child: LayoutBuilder(builder: (context, box) {
          final cols = (box.maxWidth / (StuHome.teacherCardW + AppSpace.sm)).floor().clamp(2, 8);
          return Column(mainAxisSize: MainAxisSize.min, children: [
            for (var r = 0; r * cols < teachers.length; r++) ...[
              if (r > 0) const SizedBox(height: AppSpace.sm),
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < cols; i++) ...[
                    if (i > 0) const SizedBox(width: AppSpace.xs),
                    Expanded(
                      child: r * cols + i < teachers.length
                          ? Center(
                              child: TeacherFigureCard(
                                data: teachers[r * cols + i],
                                toneKey: keys[r * cols + i],
                                onTap: () => onOpen(teachers[r * cols + i]),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ]),
              ),
            ],
          ]);
        }),
      ),
    );
  }
}
