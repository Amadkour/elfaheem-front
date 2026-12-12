// Home v2: the values the section tests and the review renders share.
import 'package:flutter_education_app/features/courses/category/categories_provider.dart' show CategoryModel;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart';
import 'package:flutter_education_app/features/home/student/home_market.dart';
import 'package:flutter_education_app/features/home/student/home_provider.dart' show InstructorData;
import 'package:flutter_education_app/features/home/student/models.dart' show TeacherProfileData;
import 'package:flutter_education_app/features/home/student/schedule/day_planner.dart';

/// 16:15 on a plain day (the planner's wall clock).
final hv2Now = DateTime(2026, 12, 9, 16, 15);

SchedulePlan hv2Plan({Map<String, String> choices = const {}}) => generateSchedule(
      ScheduleInput(
        today: hv2Now,
        fixed: [
          PlanFixed(id: 'session:1', kind: PlanKind.live, title: 'الرياضيات: الدوال الأسية', start: DateTime(2026, 12, 9, 17), end: DateTime(2026, 12, 9, 17, 50), courseId: 2),
          PlanFixed(id: 'meeting:9', kind: PlanKind.meeting, title: 'اجتماع وليّ الأمر', start: DateTime(2026, 12, 9, 17, 20), end: DateTime(2026, 12, 9, 17, 50)),
          PlanFixed(id: 'session:0', kind: PlanKind.live, title: 'مراجعة الخط العربي: الدرس ٣', start: DateTime(2026, 12, 9, 9, 10), end: DateTime(2026, 12, 9, 9, 40), courseId: 1),
        ],
        courses: const [
          PlanCourse(id: 1, title: 'أساسيات الخط العربي', remaining: [PlanLesson(id: 14, title: 'أساسيات الخط العربي: الدرس ٤', minutes: 30)]),
          PlanCourse(id: 3, title: 'الفيزياء', remaining: [PlanLesson(id: 31, title: 'الفيزياء: قوانين نيوتن والحركة على المستوى المائل', minutes: 60)]),
        ],
        continueCourseId: 1,
        choices: choices,
      ),
      hv2Now,
    );

Journey hv2Journey({int steps = 4, int at = 1}) => Journey.fromJson({
      'source': 'roadmap',
      'done': at,
      'total': steps,
      'next': {'id': at + 1, 'name_ar': _roads[at % _roads.length], 'name_en': 'Step ${at + 1}', 'kind': 'continue'},
      'steps': [
        for (var i = 0; i < steps; i++)
          {
            'id': i + 1,
            'name_ar': _roads[i % _roads.length],
            'name_en': 'Course number ${i + 1} of the path',
            'state': i < at ? 'completed' : (i == at ? 'in_progress' : 'not_started'),
            'current': i == at,
          },
      ],
    })!;

const _roads = ['أساسيات الخط', 'قواعد النسخ', 'خط الرقعة', 'الخط الديواني', 'الخط الكوفي المربّع والزخرفة', 'الثلث', 'الإجازة'];

List<InstructorData> hv2Teachers([int n = 6]) => [
      for (var i = 0; i < n; i++)
        InstructorData(
          doctorRate: 4.9 - i * .1,
          totalCourses: 3,
          gender: const ['female', 'male', 'female', 'female', 'male', null][i % 6],
          teacher: TeacherProfileData(
            id: i + 1,
            name: const ['أ. ليلى نبيل', 'د. كريم فؤاد عبد الرحمن', 'أ. منى سالم', 'د. هالة عمر', 'أ. سامي علي', 'م. عمر حسن'][i % 6],
            gmail: '',
            role: 'teacher',
            isVerified: true,
            isActive: true,
            loginTimes: 0,
            registrationStep: 'done',
            createdAt: DateTime(2026),
          ),
        ),
    ];

const hv2Explore = [
  HomeExploreItem(name: 'الهندسة الفراغية', teacher: 'أ. منى سالم', lessons: 24),
  HomeExploreItem(name: 'الكيمياء العضوية والتفاعلات الكيميائية المتقدمة', teacher: 'د. هالة عمر', lessons: 18),
  HomeExploreItem(name: 'قواعد اللغة', teacher: 'أ. سامي علي', lessons: 12),
  HomeExploreItem(name: 'برمجة بايثون', teacher: 'م. عمر حسن', lessons: 30),
];

List<CategoryModel> hv2Subjects() => [
      for (final (i, n) in const ['الرياضيات', 'العلوم', 'اللغة العربية', 'اللغة الإنجليزية', 'الحاسب الآلي', 'التاريخ', 'الفنون', 'القرآن الكريم'].indexed)
        CategoryModel(id: '$i', nameAr: n, nameEn: const ['Mathematics', 'Science', 'Arabic', 'English', 'Computer science', 'History', 'Arts', 'Quran'][i], imageUrl: null, description: ''),
    ];

const hv2Books = [
  HomeBookItem(id: 1, kind: 'summary', title: 'ملخص الجبر والهندسة', author: 'أ. منى سالم', subject: 'الرياضيات', grade: 'الصف الثالث الثانوي'),
  HomeBookItem(id: 2, kind: 'revision', title: 'المراجعة النهائية', author: 'د. كريم فؤاد عبد الرحمن', subject: 'الفيزياء'),
  HomeBookItem(id: 3, kind: 'exams', title: 'تجميعة امتحانات السنوات السابقة مع الإجابات النموذجية', author: 'أ. ليلى نبيل', grade: 'الصف الأول'),
  HomeBookItem(id: 4, kind: 'reference', title: 'مرجع النحو', subject: 'اللغة العربية'),
  HomeBookItem(id: 5, kind: 'booklet', title: 'كتيّب القوانين', author: 'م. عمر حسن'),
  HomeBookItem(id: 6, kind: 'ebook', title: 'كتاب الكيمياء', author: 'د. هالة عمر', subject: 'الكيمياء'),
];

/// My grade's study subjects (subject COURSES: two of mine with progress, one saved) and the next grade's.
const hv2Levels = HomeLevels(
  country: 'EG',
  own: HomeLevel(gradeId: 9, stageId: 2, name: 'الصف الثالث الإعدادي', subjects: [
    HomeLevelSubject(id: 11, name: 'الجبر والهندسة للصف الثالث الإعدادي — الفصل الدراسي الأول', subject: 'الرياضيات', teacher: 'أ. محمد عبد الرحمن', mine: true, progress: 62),
    HomeLevelSubject(id: 12, name: 'العلوم المتكاملة', subject: 'العلوم', teacher: 'د. هالة عمر', mine: true, progress: 0),
    HomeLevelSubject(id: 13, name: 'النحو والبلاغة', subject: 'اللغة العربية', teacher: 'أ. سارة', saved: true),
    HomeLevelSubject(id: 14, name: 'English Grammar', subject: 'اللغة الإنجليزية'),
    HomeLevelSubject(id: 15, name: 'الدراسات الاجتماعية'),
  ]),
  next: HomeLevel(gradeId: 10, stageId: 3, name: 'الصف الأول الثانوي', subjects: [
    HomeLevelSubject(id: 16, name: 'الفيزياء للمرحلة الثانوية', subject: 'الفيزياء', teacher: 'م. عمر حسن'),
    HomeLevelSubject(id: 17, name: 'الكيمياء', subject: 'الكيمياء'),
    HomeLevelSubject(id: 18, name: 'الأحياء', teacher: 'د. منى'),
  ]),
);

/// /me/home's `library_saved`: a saved study subject, a saved learning course and a saved book.
const hv2SavedRaw = <Map<String, dynamic>>[
  {'kind': 'course', 'id': 13, 'name_ar': 'النحو والبلاغة', 'name_en': 'Grammar', 'program_kind': 'subject', 'teacher_name': 'أ. سارة'},
  {'kind': 'course', 'id': 21, 'name_ar': 'أساسيات التصوير', 'name_en': 'Photography basics', 'program_kind': 'course'},
  {'kind': 'book', 'id': 4, 'name_ar': 'مرجع النحو', 'name_en': 'Grammar reference', 'book_kind': 'reference', 'author': 'م. عمر'},
  {'kind': 'video', 'id': 9, 'name_ar': 'x'},
];
