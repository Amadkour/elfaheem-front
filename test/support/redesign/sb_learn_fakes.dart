// S-B learn screens: demo data (CAST.md: Faisal, أ. ماجد الشهري, الرياضيات ثاني ثانوي, الدوال اللوغاريتمية) and the
// small fakes the layout tests and goldens share.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/records/records_api.dart';
import 'package:flutter_education_app/features/sessions/material/components/lesson_material_view.dart';
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show AppAccent;
import 'package:flutter_education_app/features/sessions/video/vod_full_chrome.dart';
import 'package:flutter_education_app/features/sessions/video/vod_lesson_page.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// POST /courses/{id}/unlock that answers with an error (or succeeds when [statusCode] is null).
class SbLearnUnlock {
  SbLearnUnlock({this.statusCode, this.detail = const {}});

  final int? statusCode;
  final Map<String, dynamic> detail;
  final calls = <String>[];

  Future<void> call(String code) async {
    calls.add(code);
    if (statusCode == null) return;
    throw ApiException(statusCode: statusCode!, message: 'error', body: {'detail': detail}, code: detail['code']?.toString());
  }
}

/// The library over a fixed list.
class SbLearnRecordsApi implements RecordsApi {
  SbLearnRecordsApi(this.items);

  final List<RecordItem> items;

  @override
  Future<List<RecordItem>> list() async => items;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

RecordItem _rec(int id, int meeting, String title, String day, double seconds, {String status = 'done'}) => RecordItem.fromJson({
      'recording_id': id,
      'kind': 'meeting',
      'status': status,
      'quality': '720p',
      'destination': 'google_drive',
      'duration_seconds': seconds,
      'created_at': '2026-11-${day}T17:20:00',
      'title': title,
      'meeting': {
        'id': meeting,
        'title': meeting == 1 ? _t('الرياضيات', 'Mathematics') : _t('الفيزياء', 'Physics'),
        'starts_at': '2026-11-${day}T16:30:00'
      },
      'can_edit': false,
      'can_play': status == 'done',
    })!;

/// Two groups (maths three, physics two), as the reference draws them.
List<RecordItem> sbRecords() => [
      _rec(1, 1, _t('الدوال العكسية', 'Inverse functions'), '17', 2980),
      _rec(2, 1, _t('مراجعة الوحدة الأولى', 'Unit 1 review'), '22', 3000),
      _rec(3, 1, _t('تحويلات الدوال', 'Function transformations'), '15', 2912),
      _rec(4, 2, _t('قوانين نيوتن', "Newton's laws"), '24', 3000),
      _rec(5, 2, _t('الحركة في بعد واحد', 'Motion in one dimension'), '17', 2955),
    ];

SessionMaterialModel sbMaterial(int id, String name, {SessionMaterialType type = SessionMaterialType.video}) =>
    SessionMaterialModel(id: id, sessionId: 8, name: name, type: type, order: id, createdAt: DateTime(2026), durationSeconds: 1920, completed: false);

/// The lesson content of "الدوال اللوغاريتمية" with the quiz in [quiz].
Widget sbLessonView({LessonQuizState quiz = LessonQuizState.start}) => Builder(builder: (context) {
      final g = AppSpace.gutter(MediaQuery.sizeOf(context).width);
      return Padding(
        padding: EdgeInsets.all(g),
        child: LessonMaterialView(
          video: LessonVideoData(
            minutes: 38,
            stoppedAt: const Duration(minutes: 12, seconds: 30),
            progress: 0.33,
            onPlay: () {},
          ),
          files: [
            LessonFileData(kind: LessonFileKind.pdf, title: _t('ملخص الدرس', 'Lesson summary'), meta: _t('PDF، ٤ صفحات', 'PDF, 4 pages'), done: true, onTap: () {}),
            LessonFileData(kind: LessonFileKind.doc, title: _t('ورقة عمل', 'Worksheet'), meta: _t('صفحتين', '2 pages'), onTap: () {}),
            LessonFileData(kind: LessonFileKind.image, title: _t('جدول اللوغاريتمات', 'Logarithm table'), meta: _t('صورة', 'Picture'), done: true, onTap: () {}),
            LessonFileData(kind: LessonFileKind.link, title: _t('تمارين إضافية', 'Extra exercises'), meta: _t('رابط', 'Link'), onTap: () {}),
            LessonFileData(kind: LessonFileKind.recorded, title: _t('تسجيل حصة المراجعة', 'Review class recording'), meta: _t('ننزّله ٦٢٪', 'Downloading 62%'), downloading: 0.62, onTap: () {}),
            LessonFileData(kind: LessonFileKind.cards, title: _t('بطاقات مراجعة', 'Review cards'), meta: _t('١٢ بطاقة', '12 cards'), onTap: () {}),
          ],
          quiz: LessonQuizData(
            state: quiz,
            questions: 10,
            minutes: 15,
            score: quiz == LessonQuizState.passed ? 90 : 55,
            left: quiz == LessonQuizState.start ? 3 : 2,
            onOpen: () {},
          ),
        ),
      );
    });

/// The lesson player page around a stand-in stage (no video controller in a test).
Widget sbPlayerPage({required bool wide, Widget? stage}) => Builder(builder: (context) {
      final w = MediaQuery.sizeOf(context).width;
      final box = stage ?? sbStage();
      final isWide = wide && w >= 1000;
      return VodLessonLayout(
        wide: isWide,
        header: VodLessonHeader(
          title: _t('٨. الدوال اللوغاريتمية', '8. Logarithmic functions'),
          subtitle: _t('الرياضيات ٢ ثانوي، أ. ماجد الشهري', 'Maths 2nd secondary, Mr Majed Alshehri'),
          onBack: () {},
          trailing: isWide ? VodPagePill(label: _t('باقي لك ٧ مشاهدات هالشهر', '7 views left this month')) : null,
        ),
        player: isWide
            ? ClipRRect(borderRadius: BorderRadius.circular(AppRadius.cardWide), child: AspectRatio(aspectRatio: 16 / 9, child: box))
            : SizedBox(height: (w * 9 / 16).clamp(200.0, 440.0).toDouble(), child: box),
        actions: VodLessonActions(onDownload: () {}, onSummary: () {}),
        list: VodLessonList(position: 8, total: 24, entries: [
          VodLessonEntry(number: 6, title: _t('مراجعة الوحدة الأولى', 'Unit 1 review'), state: VodLessonState.done, badge: '42:00', onTap: () {}),
          VodLessonEntry(number: 7, title: _t('الدوال الأسية', 'Exponential functions'), state: VodLessonState.live, badge: _t('مباشر', 'Live'), onTap: () {}),
          VodLessonEntry(number: 8, title: _t('الدوال اللوغاريتمية', 'Logarithmic functions'), state: VodLessonState.current, caption: _t('تشتغل الحين، ٤٨٪', 'Playing now, 48%'), badge: '38:10'),
          VodLessonEntry(number: 9, title: _t('خصائص اللوغاريتمات', 'Properties of logarithms'), state: VodLessonState.locked, badge: '32:00'),
          VodLessonEntry(number: 10, title: _t('حل المعادلات الأسية', 'Solving exponential equations'), state: VodLessonState.locked, caption: _t('حصة الأحد', 'Sunday class'), badge: '50:00'),
          VodLessonEntry(number: 11, title: _t('اختبار الوحدة الثانية', 'Unit 2 test'), state: VodLessonState.locked, caption: _t('الخميس', 'Thursday'), badge: _t('٢٠ سؤال', '20 questions')),
        ]),
      );
    });

/// [stage] under the lesson page's own controls.
Widget sbWithBar(Widget stage) => Stack(fit: StackFit.expand, children: [
      stage,
      Builder(
        builder: (context) => Align(
          alignment: Alignment.bottomCenter,
          child: VodPageBar(
            playing: true,
            time: '18:24 / 38:10',
            speed: '1.25×',
            onPlay: () {},
            onBack: () {},
            onForward: () {},
            onSpeed: () {},
            onListen: () {},
            onSettings: () {},
            onFullScreen: () {},
            seek: VodSeekBar(
              fraction: .48,
              buffered: .62,
              dragging: false,
              accent: context.colors.kit.warmTone.color,
              previewLabel: '',
              line: VodPageBar.line,
              onStart: (_) {},
              onUpdate: (_) {},
              onEnd: () {},
            ),
          ),
        ),
      ),
    ]);

/// A stand-in for the playing video (no controller in a test): the design's board on the learn glow.
Widget sbStage() => sbWithBar(Builder(builder: (context) {
      final c = context.colors;
      return AppAreaScope(
        area: AppArea.learn,
        child: Builder(builder: (context) {
          final set = AppAreaScope.of(context);
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.6, -1),
                radius: 1.4,
                colors: [set.heroA, set.heroMid, set.heroEnd],
              ),
            ),
            child: FractionallySizedBox(
              widthFactor: 0.86,
              heightFactor: 0.68,
              alignment: const Alignment(0, -0.6),
              child: DecoratedBox(
                decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.nav)),
                child: Center(
                  child: Text(_t('لو٢ ٨ = ٣', 'log2 8 = 3'),
                      style: AppType.headline(context).copyWith(color: c.kit.ink, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          );
        }),
      );
    }));

/// The player over the whole screen (SubjectProfile fs-video): [VodFullChrome] over the stand-in picture.
Widget sbFullPlayer({bool playing = false}) => Stack(fit: StackFit.expand, children: [
      const _FullBoard(),
      Builder(
        builder: (context) => VodFullChrome(
          title: _t('شرح المحاضرة: تكملة المربع', 'Lecture: completing the square'),
          elapsed: '08:12',
          total: '23:00',
          speed: '1.25×',
          onExit: () {},
          onSpeed: () {},
          onMore: () {},
          center: VodFullTransport(playing: playing, onPlay: () {}),
          seek: VodSeekBar(
            fraction: .36,
            buffered: .5,
            dragging: false,
            accent: context.colors.kit.accent(AppAccent.sun).color,
            previewLabel: '08:12',
            line: kVodFullLine,
            onStart: (_) {},
            onUpdate: (_) {},
            onEnd: () {},
          ),
        ),
      ),
    ]);

/// A lecture's picture as the design draws it: a glass board on the area's glow.
class _FullBoard extends StatelessWidget {
  const _FullBoard();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final box = MediaQuery.sizeOf(context);
    final phone = box.width < 700;
    final line = AppType.headline(context).copyWith(color: c.onHero);
    return Material(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: const Alignment(.6, -1), radius: 1.4, colors: [c.kit.primary, c.kit.deep]),
        ),
        child: Padding(
          padding: phone
              ? const EdgeInsets.fromLTRB(20, 106, 20, 280)
              : EdgeInsets.fromLTRB(box.width * .06, 58, box.width * .06, 134),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: phone ? 16 : 56, vertical: phone ? 20 : 52),
            decoration: BoxDecoration(
              color: c.heroGlass,
              borderRadius: BorderRadius.circular(AppRadius.block),
              border: Border.all(color: c.heroGlassBorder),
            ),
            child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_t('الدالة: كل مدخل له مخرج واحد', 'A function: one output for every input'), style: line),
              const SizedBox(height: AppSpace.md),
              Text(_t('د(س) = ٢س + ٣', 'f(x) = 2x + 3'), style: line),
              const SizedBox(height: AppSpace.md),
              Text(_t('د(٤) = ١١', 'f(4) = 11'), style: line.copyWith(color: c.onHeroMuted)),
            ])),
          ),
        ),
      ),
    );
  }
}
