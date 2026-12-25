// lib/features/courses/seats/seat_course_requests.dart — the booking requests of ONE course on the teacher's course
// page (Home tab, D-2910): the same inbox as the requests page (SeatInboxSection), filtered to this course, in a box
// that opens by itself while requests wait. Draws nothing for a course that is not joined by request, or while the
// kill switch `courses.seat_requests` is off.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_space/course_section_box.dart';
import 'package:flutter_education_app/features/courses/seats/seat_inbox.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';

class CourseSeatRequestsBlock extends StatefulWidget {
  const CourseSeatRequestsBlock({super.key, required this.courseId, this.api, this.padding = EdgeInsets.zero});

  final int courseId;
  final SeatsApi? api;
  final EdgeInsetsGeometry padding;

  @override
  State<CourseSeatRequestsBlock> createState() => _CourseSeatRequestsBlockState();
}

class _CourseSeatRequestsBlockState extends State<CourseSeatRequestsBlock> {
  late final SeatInboxController _c = SeatInboxController(api: widget.api, courseId: widget.courseId);

  @override
  void initState() {
    super.initState();
    if (!seatRequestsOff()) _c.load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (seatRequestsOff()) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final d = _c.data;
        // only a course joined by request has a seat plan; before the first answer nothing is drawn
        if (d == null || !d.courses.any((x) => x.id == widget.courseId)) return const SizedBox.shrink();
        final waiting = d.items.where((r) => r.pending).length;
        return Padding(
          padding: widget.padding,
          child: CourseSectionBox(
            key: ValueKey('course_seat_requests.${widget.courseId}'),
            icon: Icons.event_seat_outlined,
            title: 'bkr_requests_title'.tr,
            count: _c.status == 'pending' && waiting > 0 ? waiting : null,
            initiallyOpen: waiting > 0,
            builder: (_) => SeatInboxSection(controller: _c),
          ),
        );
      },
    );
  }
}
