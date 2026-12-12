// VISUAL review renders of the teacher's live screens (Tea1Live: prejoin, room + host chrome, lobby, ended): 390x844
// and 1360x900, Arabic and English, light, CAST demo data (the maths class). Compared by eye with
// D:/platform/redesign-ref/ref/teacher/04{6..9}_Tea1Live_*.png. Not a CI suite. The room itself needs a LiveKit Room;
// what is rendered here is the room's own frame (LiveRoomFrame with its top row, strip, side card and bar) over a
// stand-in stage.
//
//   flutter test test/visual/redesign/t1/t1_live_golden_test.dart --update-goldens [--plain-name prejoin]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/live/live_lobby_sheets.dart' show LobbyBody, LobbyCardFrame, QuickGuestLinkCard;
import 'package:flutter_education_app/features/live/live_participant_controls.dart' show LiveHostControlsBar;
import 'package:flutter_education_app/features/live/live_room.dart' show LiveLink, LobbyRequest;
import 'package:flutter_education_app/features/live/live_self_view.dart' show SelfViewShape;
import 'package:flutter_education_app/features/live/room/prejoin_teacher.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_control_bar.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_teacher_ended.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_top_row.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_palette.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_room_ended.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_room_frame.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_side_card.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

Widget _prejoin() => TeacherPreJoinLayout(
      lessonTitle: _t('المتتابعات الهندسية', 'Geometric sequences'),
      userName: _t('أ. محمود سعيد', 'Mr Mahmoud Said'),
      classLine: _t('الرياضيات ٣ ثانوي، مجموعة أ', 'Maths, grade 12, group A'),
      timeLine: _t('اليوم ٧:٣٠ – ٨:٢٠ م', 'Today 7:30 – 8:20 pm'),
      liveNow: true,
      waitingCount: 7,
      micOn: true,
      camOn: true,
      micLevel: 0.7,
      onToggleMic: () {},
      onToggleCam: () {},
      busy: false,
      onJoin: () {},
      onBack: () {},
      joinLabel: _t('ادخل الآن', 'Enter now'),
      mics: const [('a', 'AirPods Pro'), ('b', 'Built-in microphone')],
      cams: const [('c', 'FaceTime HD'), ('d', 'USB camera')],
      speakers: const [('s', 'AirPods Pro'), ('t', 'Speakers')],
      selectedSpeaker: 's',
      onSpeakerChanged: (_) {},
      onSettings: () {},
      selectedMic: 'a',
      selectedCam: 'c',
      onMicChanged: (_) {},
      onCamChanged: (_) {},
      previewShape: SelfViewShape.box,
      onPreviewShape: (_) {},
      recordingNote: true,
    );

/// The teacher's board on the stage (the real room draws the board / share / camera here).
class _Board extends StatelessWidget {
  const _Board();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final phone = MediaQuery.sizeOf(context).width < 700;
    final style = AppType.headline(context).copyWith(fontWeight: FontWeight.w400);
    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(
        decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(phone ? AppRadius.card : AppRadius.hero)),
      ),
      Padding(
        padding: EdgeInsets.all(phone ? AppSpace.ml : AppSpace.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_t('المتتابعة الهندسية', 'The geometric sequence'), style: AppType.headline(context).copyWith(color: c.kit.primary)),
            for (final line in ['aₙ = a₁ · rⁿ⁻¹', '3, 6, 12, 24, …  ⇒  r = 2', 'Sₙ = a₁(rⁿ − 1) / (r − 1)']) ...[
              const SizedBox(height: AppSpace.lg),
              Text(line, textDirection: TextDirection.ltr, style: style),
            ],
          ],
        ),
      ),
      PositionedDirectional(
        top: AppSpace.md,
        end: AppSpace.md,
        child: LiveBoardPager(page: 2, pages: 5, onPrevious: () {}, onNext: () {}),
      ),
      PositionedDirectional(
        bottom: AppSpace.md,
        start: AppSpace.md,
        child: SizedBox(
          width: phone ? 112 : 206,
          height: phone ? 88 : 156,
          child: LiveSelfCard(name: _t('محمود', 'Mahmoud'), note: _t('أنت، تشارك السبورة', 'You, sharing the board')),
        ),
      ),
    ]);
  }
}

/// (name, note, microphone, camera, hand)
List<(String, String, bool, bool, bool)> _people() => [
      (_t('أ. حسام فؤاد', 'Mr Hossam'), _t('معلم مشارك', 'Co-teacher'), true, false, false),
      (_t('كريم محمود', 'Karim'), _t('يتحدث الآن', 'Speaking now'), true, false, false),
      (_t('يوسف عادل', 'Youssef'), _t('طالب', 'Student'), false, false, false),
      (_t('مروان سامي', 'Marwan'), _t('رفع يده', 'Hand raised'), false, true, true),
      (_t('سليم طارق', 'Selim'), _t('طالب', 'Student'), false, false, false),
      (_t('نور الدين علي', 'Nour'), _t('رفع يده', 'Hand raised'), false, false, true),
      (_t('عمر خالد', 'Omar'), _t('طالب', 'Student'), false, false, false),
    ];

List<LivePersonAction> _menu() => [
      LivePersonAction(id: 'draw', label: _t('مسموح بالرسم', 'May draw'), on: true, onTap: () {}),
      LivePersonAction(id: 'share', label: _t('مسموح بالمشاركة', 'May share'), on: false, onTap: () {}),
      LivePersonAction(id: 'cam', label: _t('اطلب منه فتح الكاميرا', 'Ask for the camera'), icon: Icons.videocam_outlined, onTap: () {}),
      LivePersonAction(id: 'remove', label: _t('إزالة من الغرفة', 'Remove from the room'), icon: Icons.close_rounded, danger: true, onTap: () {}),
    ];

Widget _side({bool inSheet = false}) => LiveSideCard(
      inSheet: inSheet,
      selected: 'people',
      tabs: [
        LiveSideTab(id: 'people', label: _t('المشاركون', 'People'), count: 9, onTap: () {}),
        LiveSideTab(id: 'chat', label: _t('الدردشة', 'Chat'), count: 4, onTap: () {}),
        LiveSideTab(id: 'hands', label: _t('الأيدي', 'Hands'), count: 2, onTap: () {}),
      ],
      footer: LiveHostControlsBar(onMuteAll: () {}, onLockChanged: (_) {}, onEndForAll: () {}, locked: true, gated: false),
      child: LivePeopleList(people: [
        for (final (i, (name, note, mic, cam, hand)) in _people().indexed)
          LivePerson(
            id: 'p$i',
            name: name,
            note: note,
            micOn: mic,
            camOn: cam,
            handUp: hand && i == 3,
            onHand: () {},
            onMic: () {},
            onCam: () {},
            actions: _menu(),
          ),
      ]),
    );

Widget _bar() {
  LiveControlAction a(String id, IconData icon, String ar, String en, {bool on = false, int badge = 0, bool pinned = false}) =>
      LiveControlAction(key: ValueKey('live_room.$id'), icon: icon, label: _t(ar, en), active: on, badge: badge, pinned: pinned, onTap: () {});
  final mic = a('mic', Icons.mic_none_rounded, 'كتم', 'Mute'), cam = a('camera', Icons.videocam_outlined, 'الكاميرا', 'Camera');
  final share = a('share', Icons.co_present_outlined, 'مشاركة', 'Share', on: true);
  final draw = a('annotate', Icons.edit_outlined, 'تعليق', 'Annotate'), quiz = a('quiz', Icons.check_box_outlined, 'اختبار', 'Quiz');
  final people = a('people', Icons.people_outline_rounded, 'الناس', 'People', on: true);
  final chat = a('chat', Icons.chat_bubble_outline_rounded, 'الدردشة', 'Chat', badge: 4, pinned: true);
  final hand = a('hand', Icons.back_hand_outlined, 'الأيدي', 'Hands', badge: 2);
  final react = a('react', Icons.sentiment_satisfied_alt_rounded, 'تفاعل', 'React'), sound = a('sound', Icons.volume_up_outlined, 'الصوت', 'Sound');
  return LiveControlBar(
    primary: [mic, cam, share, hand],
    secondary: [chat, draw, quiz, people, react, sound],
    groups: [
      [mic, cam],
      [share, draw, quiz],
      [people, chat, hand, react],
      [sound],
    ],
    end: LiveControlAction(key: const ValueKey('live_room.end'), icon: Icons.call_end_rounded, label: _t('إنهاء', 'End'), onTap: () {}),
  );
}

Widget _room({bool lobby = false}) => Builder(builder: (context) {
      final wide = MediaQuery.sizeOf(context).width >= kLiveSideBreakpoint;
      return Stack(fit: StackFit.expand, children: [
        const LiveRoomBackdrop(),
        LiveRoomFrame(
          top: LiveTopRow(
            classroom: true,
            title: _t('المتتابعات الهندسية، الرياضيات ٣ث', 'Geometric sequences, maths 12'),
            locked: true,
            onLocked: () {},
            peopleCount: 9,
            onPeople: () {},
            waitingCount: lobby ? 0 : 3,
            onWaiting: () {},
            liveFor: const Duration(minutes: 24, seconds: 13),
            netLowered: lobby,
            recording: LiveTopRecording(
              phase: LiveRecPhase.recording,
              elapsed: const Duration(minutes: 24, seconds: 13),
              onRecord: () {},
              onPause: () {},
              onStop: () {},
            ),
            onMinimize: () {},
          ),
          stage: const _Board(),
          strip: LiveStrip(
            count: 6,
            itemBuilder: (context, i) {
              final (name, _, mic, _, hand) = _people()[i + 1];
              return LiveStripTile(name: name, micOn: mic, speaking: i == 0, handUp: hand);
            },
          ),
          side: wide ? _side() : null,
          bar: _bar(),
        ),
      ]);
    });

/// The phone's participants (the room opens them in a sheet).
Widget _peopleSheet() => Stack(fit: StackFit.expand, children: [
      _room(),
      Align(
        alignment: Alignment.bottomCenter,
        child: FractionallySizedBox(
          heightFactor: .82,
          child: Material(
            color: LivePalette.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
            clipBehavior: Clip.antiAlias,
            child: _side(inSheet: true),
          ),
        ),
      ),
    ]);

Widget _lobbyBody() => LobbyBody(
      loading: false,
      error: null,
      courseClass: true,
      waiting: [
        LobbyRequest(id: 'r1', name: _t('خالد منصور', 'Khaled'), isGuest: true, requestedAt: DateTime.now().toUtc()),
        LobbyRequest(id: 'r2', name: _t('تامر حسني', 'Tamer'), requestedAt: DateTime.now().toUtc(), lateMinutes: 12),
        LobbyRequest(id: 'r3', name: _t('أ. عبد الرحمن', 'Mr Abdelrahman'), isGuest: true),
      ],
      everyoneNeedsApproval: false,
      guestsJoinAutomatically: false,
      onAdmit: (_) {},
      onReject: (_) {},
      onAdmitAll: () {},
      onRefresh: () {},
      onEveryoneNeedsApproval: (_) {},
      onGuestsJoinAutomatically: (_) {},
      quickLink: QuickGuestLinkCard(
        loading: false,
        busy: false,
        error: null,
        link: const LiveLink(url: 'https://alfheemacademy.com/g/abc', token: 'abc', hasPin: true, maxGuests: 5, direct: true),
        onRetry: () {},
        onMakeDirect: () {},
        onDirectChanged: (_) {},
        onCopy: () {},
        onShare: () {},
        onToggleQr: () {},
      ),
    );

Widget _lobbyOverRoom() => Builder(
      builder: (context) => Stack(fit: StackFit.expand, children: [
        _room(lobby: true),
        if (MediaQuery.sizeOf(context).width >= 700)
          LobbyCardFrame(child: _lobbyBody())
        else
          Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              color: context.colors.cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
              clipBehavior: Clip.antiAlias,
              child: _lobbyBody(),
            ),
          ),
      ]),
    );

/// The two ways a room closes on its own (room.dart shows one of them in a dialog).
Widget _dropped() => Stack(fit: StackFit.expand, children: [
      const LiveRoomBackdrop(),
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.ml),
          child: Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
            for (final kind in [LiveEndedKind.lost, LiveEndedKind.otherDevice])
              SizedBox(width: 350, child: LiveRoomEndedCard(kind: kind, onRejoin: () {}, onClose: () {})),
          ]),
        ),
      ),
    ]);

Widget _ended() => TeacherEndedView(
      summary: LiveEndSummary(
        title: _t('المتتابعات الهندسية', 'Geometric sequences'),
        subtitle: _t('الرياضيات ٣ ثانوي، مجموعة أ', 'Maths, grade 12, group A'),
        duration: const Duration(minutes: 50),
        attended: 7,
        guests: 2,
        recorded: true,
        recordingProgress: .6,
      ),
      onBack: () {},
      onAddMaterials: () {},
    );

void main() {
  late StorageService storage;
  setUp(() async => storage = await kitGoldenSetUp());

  Future<void> render(WidgetTester tester, String name, Widget Function() build, {bool grow = true}) =>
      kitRender(tester, 't1/live_$name', build, storage: storage, modes: const [false], scaffold: true, grow: grow);

  testWidgets('t1 live prejoin', (t) => render(t, 'prejoin', _prejoin));
  testWidgets('t1 live room', (t) => render(t, 'room', _room, grow: false));
  testWidgets(
      't1 live menu',
      (t) => kitRender(t, 't1/live_room_menu', _room,
          storage: storage,
          modes: const [false],
          langs: const ['ar'],
          sizes: const [Size(1360, 900)],
          grow: false,
          root: true,
          act: (t) => t.tap(find.descendant(of: find.byType(LiveSideCard), matching: find.byIcon(Icons.more_vert_rounded)).at(3))));
  testWidgets(
      't1 live people',
      (t) => kitRender(t, 't1/live_people', _peopleSheet,
          storage: storage, modes: const [false], langs: const ['ar'], sizes: const [Size(390, 844)], grow: false));
  testWidgets('t1 live dropped', (t) => render(t, 'dropped', _dropped, grow: false));
  testWidgets('t1 live lobby', (t) => render(t, 'lobby', _lobbyOverRoom, grow: false));
  testWidgets('t1 live ended', (t) => render(t, 'ended', _ended, grow: false));
}
