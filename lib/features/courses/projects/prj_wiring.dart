// lib/features/courses/projects/prj_wiring.dart — where the course projects (D-2760) meet the rest of the app (F6): the two tab
// bodies of the course page, and the openers that push the pages of the packages (the student page, the workspace and the
// grading page are deferred web parts: they pull the code editor). The course page makes NO request of its own for the
// projects: the student tab draws `page.projects` from the profile, the staff tab loads its list when it is opened.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart';

import 'prj_api.dart';
import 'prj_course_section.dart';
import 'prj_models.dart';
import 'prj_requirement_picker.dart' show RemotePrjContentSource;
import 'prj_staff_list.dart';
import 'prj_student_page.dart';
import 'prj_submit_sheet.dart';
import 'workspace/prj_markdown_view.dart';

/// The description of a project: markdown without HTML (D-2764).
Widget prjDescriptionBuilder(BuildContext context, String markdown) => PrjMarkdownView(data: markdown);

/// What a requirement line opens: the exam (its page), or the course (a lesson or a material sits in its Sessions tab).
Future<void> openPrjTarget(BuildContext context, int courseId, PrjTarget target) async {
  if (target.type == 'exam' && target.examId != null) {
    await Navigator.of(context).pushNamed('/exams/${target.examId}');
    return;
  }
  await AppNavigator.openCourse(courseId);
}

/// The student's project page. [onChanged] runs when it closes (the course page reloads its block).
Future<void> openPrjProject(BuildContext context, {required int courseId, required int projectId, VoidCallback? onChanged}) async {
  await Navigator.of(context).push(MaterialPageRoute(
    settings: const RouteSettings(name: '/course-project'),
    builder: (_) => PrjStudentPage(
      courseId: courseId,
      projectId: projectId,
      api: RemotePrjApi(),
      descriptionBuilder: prjDescriptionBuilder,
      onOpenTarget: (t) => openPrjTarget(context, courseId, t),
      onOpenWorkspace: (me) => openPrjWorkspace(context, courseId: courseId, projectId: projectId, me: me),
    ),
  ));
  onChanged?.call();
}

/// «افتح مساحة العمل»: the workspace page (deferred), with the submit sheet of the student page.
Future<void> openPrjWorkspace(BuildContext context, {required int courseId, required int projectId, PrjMeUnlocked? me, VoidCallback? onChanged}) async {
  await Navigator.of(context).push(MaterialPageRoute(
    settings: const RouteSettings(name: '/course-project-workspace'),
    builder: (_) => deferredPrjWorkspace(
      courseId: courseId,
      projectId: projectId,
      me: me,
      help: const HelpInfoButton(pageId: kPrjHelpWorkspace),
      onSubmit: (ctx, m) => _submitFromWorkspace(ctx, courseId, m),
    ),
  ));
  onChanged?.call();
}

Future<PrjMe?> _submitFromWorkspace(BuildContext context, int courseId, PrjMeUnlocked me) async {
  PrjMe? fresh;
  final ok = await showPrjSubmitSheet(context, me: me, submit: (note) async {
    fresh = (await RemotePrjApi().submit(courseId, me.project.id, note: note)).me;
  });
  return ok == true ? fresh : null;
}

/// The grading page of a project (staff).
Future<void> openPrjGrading(BuildContext context, {required int courseId, required int projectId, required String title}) =>
    Navigator.of(context).push(MaterialPageRoute(
      settings: const RouteSettings(name: '/course-project-grading'),
      builder: (_) => deferredPrjGrading(
        courseId: courseId,
        projectId: projectId,
        title: title,
        help: const HelpInfoButton(pageId: kPrjHelpGrading),
      ),
    ));

/// A tab's top line: the page's «i».
class _TabHelp extends StatelessWidget {
  const _TabHelp();

  @override
  Widget build(BuildContext context) => const Align(
        alignment: AlignmentDirectional.centerEnd,
        child: HelpInfoButton(pageId: kPrjHelpList),
      );
}

/// The student's Projects tab: the cards of the page block (no request).
class PrjStudentTab extends StatelessWidget {
  const PrjStudentTab({super.key, required this.courseId, required this.items, this.onChanged});

  final int courseId;
  final List<PrjCard> items;

  /// A project page or the workspace closed: the course page reloads its block.
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _TabHelp(),
        PrjCourseSectionView(
          items: items,
          onOpen: (id) => openPrjProject(context, courseId: courseId, projectId: id, onChanged: onChanged),
          onOpenWorkspace: (id) => openPrjWorkspace(context, courseId: courseId, projectId: id, onChanged: onChanged),
          onOpenTarget: (t) => openPrjTarget(context, courseId, t),
        ),
      ]);
}

/// The staff's Projects tab: the panel (loads its own list when the tab opens).
class PrjStaffTab extends StatelessWidget {
  const PrjStaffTab({super.key, required this.courseId, this.onChanged});

  final int courseId;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _TabHelp(),
        PrjStaffPanel(
          courseId: courseId,
          api: RemotePrjApi(),
          content: RemotePrjContentSource(),
          onGrading: (item) => openPrjGrading(context, courseId: courseId, projectId: item.id, title: item.title),
        ),
      ]);
}
