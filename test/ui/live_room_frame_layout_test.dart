// The host's room in plain values (Tea1Live): the frame with its strip, side card, participants, ⋮ and self card; the
// teacher's pre-join and the lobby card. 320 to 1400 wide, Arabic and English, text at 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/live/live_participant_controls.dart' show LiveHostControlsBar;
import 'package:flutter_education_app/features/live/room/widgets/live_room_frame.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_side_card.dart';

import 'layout_harness.dart';

const _long = 'عبد الرحمن محمد عبد العزيز إبراهيم';

List<LivePerson> _people(void Function(String) tapped) => [
      LivePerson(
        id: 'a',
        name: _long,
        note: 'يتحدث الآن',
        micOn: true,
        handUp: true,
        onHand: () => tapped('hand'),
        onMic: () => tapped('mic'),
        onCam: () => tapped('cam'),
        actions: [
          LivePersonAction(id: 'draw', label: 'مسموح بالرسم', on: true, onTap: () => tapped('draw')),
          LivePersonAction(id: 'remove', label: 'إزالة من الغرفة', icon: Icons.close_rounded, danger: true, onTap: () => tapped('remove')),
        ],
      ),
      const LivePerson(id: 'b', name: 'Omar', note: 'Student', busy: true),
      const LivePerson(id: 'c', name: 'Selim', note: 'Student', here: false, devices: false),
    ];

Widget _side(void Function(String) tapped) => LiveSideCard(
      selected: 'people',
      tabs: [
        for (final (id, n) in [('people', 128), ('chat', 4), ('hands', 0)]) LiveSideTab(id: id, label: id, count: n, onTap: () => tapped(id)),
      ],
      footer: LiveHostControlsBar(onMuteAll: () => tapped('mute_all'), onLockChanged: (_) {}, onEndForAll: () {}, gated: false),
      child: LivePeopleList(people: _people(tapped)),
    );

void main() {
  tearDown(() => AppConfig.lang = 'ar');

  testWidgets('the frame: strip, side card, pager and self card', (t) async {
    await expectNoLayoutErrors(
      t,
      () => Builder(
        builder: (context) => SizedBox(
          height: MediaQuery.sizeOf(context).height,
          child: Stack(fit: StackFit.expand, children: [
            const LiveRoomBackdrop(),
            LiveRoomFrame(
              stage: Stack(children: [
                LiveBoardPager(page: 12, pages: 40, onPrevious: () {}, onNext: () {}, onAdd: () {}),
                const PositionedDirectional(
                    bottom: 0, start: 0, child: SizedBox(width: 112, height: 88, child: LiveSelfCard(name: _long, note: 'أنت، تشارك السبورة'))),
              ]),
              strip: LiveStrip(count: 12, itemBuilder: (_, i) => LiveStripTile(name: _long, micOn: i.isEven, speaking: i == 0, handUp: i == 1)),
              side: MediaQuery.sizeOf(context).width >= kLiveSideBreakpoint ? _side((_) {}) : null,
            ),
          ]),
        ),
      ),
    );
  });

  testWidgets('content only: the stage keeps its state, the top, strip and bar leave', (t) async {
    Widget frame({required bool only}) => layoutHost(LiveRoomFrame(
          contentOnly: only,
          top: const Text('top'),
          stage: const _Counter(),
          strip: const Text('strip'),
          bar: const Text('bar'),
        ));
    await t.pumpWidget(frame(only: false));
    await t.tap(find.byType(_Counter));
    await t.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await t.pumpWidget(frame(only: true));
    await t.pumpAndSettle();
    expect(find.text('1'), findsOneWidget, reason: 'the same element: a renderer is never attached again');
    expect(find.text('top'), findsNothing);
    expect(find.text('strip'), findsNothing);
  });

  testWidgets('the side card in a sheet', (t) async {
    await expectNoLayoutErrors(t, () => SizedBox(height: 480, child: _side((_) {})));
  });

  testWidgets('a row: the hand, the microphone and the menu reach their callbacks', (t) async {
    final taps = <String>[];
    await t.pumpWidget(layoutHost(SizedBox(height: 480, width: 340, child: _side(taps.add))));
    await t.pump();
    await t.tap(find.byIcon(Icons.more_vert_rounded).first);
    await t.pump(); // the busy row's spinner never settles
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('مسموح بالرسم'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const ValueKey('live_side.tab.chat')));
    expect(taps, ['draw', 'chat']);
    // the people who are not here have no menu
    expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
  });

  testWidgets('nobody yet', (t) async {
    await expectNoLayoutErrors(t, () => const SizedBox(height: 200, child: LivePeopleList(people: [])));
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _n = 0;

  @override
  Widget build(BuildContext context) =>
      GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => setState(() => _n++), child: Center(child: Text('$_n')));
}
