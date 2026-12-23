// lib/features/profile/student_open.dart — a student's avatar or name opens their profile for staff (D-2865, X1).
//
//   openStudentProfile(context, id, {name, imageUrl, courseId})   the entity page `/view/student/<id>` (in a master-detail
//                                                                 panel it drills in, EntityNavigator.open)
//   StudentTap(id:, name:, child:)                                [child] opens that student's profile when the viewer
//                                                                 is a teacher, an admin or an organization role; for a
//                                                                 student / parent / guest, or with no id, it is [child]
//                                                                 as it is (the server stays the real gate)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppRadius;
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:provider/provider.dart';

/// May this role open another student's profile (the server decides what it shows).
bool roleOpensStudentProfile(String? role) => role != null && role != 'student' && role != 'parent' && role != 'guest';

void openStudentProfile(BuildContext context, int? id, {String? name, String? imageUrl, int? courseId}) {
  if (id == null || id <= 0) return;
  final ref = EntityRef(EntityKind.student, id, label: name, imageUrl: imageUrl);
  if (courseId != null && MasterDetailScope.maybeOf(context) == null) {
    EntityNavigator.openFullPage(context, ref, from: EntityRef(EntityKind.course, courseId));
  } else {
    EntityNavigator.open(context, ref);
  }
}

class StudentTap extends StatelessWidget {
  const StudentTap({super.key, required this.id, required this.child, this.name, this.imageUrl, this.courseId, this.enabled});

  final int? id;
  final String? name;
  final String? imageUrl;
  final int? courseId;
  final Widget child;

  /// Overrides the role check (tests, a screen that already knows).
  final bool? enabled;

  @override
  Widget build(BuildContext context) {
    final allowed = enabled ?? _viewerAllowed(context);
    if (!allowed || id == null || id! <= 0) return child;
    final n = (name ?? '').trim();
    final label = n.isEmpty ? 'sr_open_profile'.tr : 'sr_open_profile_of'.tr.replaceAll('{name}', n);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: false,
      child: InkWell(
        key: ValueKey('sr.student.$id'),
        borderRadius: AppRadius.chipAll,
        onTap: () => openStudentProfile(context, id, name: name, imageUrl: imageUrl, courseId: courseId),
        child: child,
      ),
    );
  }

  static bool _viewerAllowed(BuildContext context) {
    try {
      return roleOpensStudentProfile(Provider.of<MyAuthProvider>(context, listen: false).currentUser?.role);
    } catch (_) {
      return false;
    }
  }
}
