## D-2864 — The student road: never empty, next lesson then a suggested course (S3) and the large bookcase (S2)

- The home road is `homeRoadFor(home, journey)` (pure, `home_roadmap.dart`): real stations only (server journey steps, else
  the enrolled courses). Two or more: the road as before, the current course tagged "Next lesson" when it has one.
  ONE course: a road only with a `next_lecture`: course (here) > next lesson > a wider gap > `road_suggest` (when sent).
  One course without a next lesson, or none: no road card. The made-up stations («أضف دورتك التالية», «واصل») are gone.
- `/me/home` `road_suggest` (one course brief, server: sr-back) is parsed tolerantly (`MeHome.roadSuggest`, absent = none).
- Path tab: the next-lesson stop under "You are here" (`RoadmapLesson`, plain value from the sessions the page loaded,
  no request); the teacher's picks stop shows the first pick only, titled `sr_road_suggested`, wider gap, dashed rail.
  The tab also exists when the course has a next lesson.
- S2: the student's home bookcase is `large: true` (as the teacher's); the cabinet page is always `grand`.
