// Reactions and voice notes in NextBrain Messages (D-2903): the pure rules, the store, the one-at-a-time player, the
// recorder's flow and no overflow from 320 px to desktop, Arabic and English, large text.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_api.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_models.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_reactions.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_store.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_voice.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const thumb = '\u{1F44D}', heart = '\u2764\uFE0F';

class _Api extends ChatApi {
  final List<String?> sent = [];
  bool refuse = false;

  @override
  Future<(List<ChatReaction>, String?)> react(int conversationId, int messageId, String? emoji) async {
    sent.add(emoji);
    if (refuse) throw Exception('blocked');
    return ([if (emoji != null) ChatReaction(emoji, 3)], emoji);
  }
}

class _Audio implements ChatAudio {
  final log = <String>[];
  final at = StreamController<Duration>.broadcast(sync: true);
  final end = StreamController<void>.broadcast(sync: true);

  @override
  Stream<Duration> get positions => at.stream;
  @override
  Stream<void> get completed => end.stream;
  @override
  Future<void> play(String url, {String? mime, Duration from = Duration.zero}) async => log.add('play $url ${from.inSeconds}');
  @override
  Future<void> pause() async => log.add('pause');
  @override
  Future<void> seek(Duration to) async => log.add('seek ${to.inSeconds}');
  @override
  Future<void> setRate(double rate) async => log.add('rate $rate');
  @override
  Future<void> stop() async {}
}

class _Rec implements ChatRecorder {
  _Rec([this.result = ChatRecorderStart.ok]);
  final ChatRecorderStart result;
  bool cancelled = false, stopped = false;

  @override
  Future<ChatRecorderStart> start() async => result;
  @override
  Stream<double> get levels => const Stream.empty();
  @override
  Future<ChatLocalFile?> stop(Duration length) async {
    stopped = true;
    return ChatLocalFile(name: 'voice.m4a', path: '/x', durationMs: length.inMilliseconds);
  }

  @override
  Future<void> cancel() async => cancelled = true;
  @override
  Future<void> dispose() async {}
}

ChatMessage msg({List<ChatReaction> reactions = const [], String? mine, List<ChatAttachment> attachments = const [], String? body = 'hello', int id = 5}) =>
    ChatMessage(id: id, clientId: 'c$id', conversationId: 1, body: body, senderId: 2, createdAt: DateTime.utc(2026, 1, 1), reactions: reactions, myReaction: mine, attachments: attachments);

const voice = ChatAttachment(id: 7, name: 'voice.m4a', mime: 'audio/mp4', ext: 'm4a', voice: true, durationMs: 65000);

void main() {
  test('one reaction each: add, replace, take back', () {
    var list = chatApplyReaction(const [], null, thumb);
    expect(list.map((r) => '${r.emoji}${r.count}'), ['${thumb}1']);
    list = chatApplyReaction([const ChatReaction(thumb, 2)], thumb, heart);
    expect(list.map((r) => '${r.emoji}${r.count}'), ['${thumb}1', '${heart}1']);
    expect(chatApplyReaction(list, heart, null).map((r) => r.emoji), [thumb]);
  });

  test('a message, a voice note and the switches parse', () {
    final m = ChatMessage.fromJson({
      'id': 1,
      'conversation_id': 2,
      'kind': 'voice',
      'reactions': [{'emoji': thumb, 'count': 2}],
      'my_reaction': thumb,
      'attachments': [{'id': 3, 'mime': 'audio/mp4', 'voice': true, 'duration_ms': 4200}],
    });
    expect(m.reactions.single.count, 2);
    expect(m.myReaction, thumb);
    expect(m.attachments.single.durationMs, 4200);
    final c = ChatConversation.fromJson({'id': 1, 'reactions_on': true, 'voice_on': true});
    expect((c.reactionsOn, c.voiceOn), (true, true));
    expect(ChatConversation.fromJson({'id': 1}).voiceOn, isFalse);
    final f = ChatLocalFile.fromJson(ChatLocalFile(name: 'voice.m4a', path: '/x', durationMs: 900).toJson());
    expect(f.durationMs, 900);
  });

  test('an event for everyone keeps my reaction; my own copy and a page replace it', () {
    final hub = ChatHub.forTest()..debugSetMyId(1);
    final t = ChatThreadController(1, hub: hub)..messages = [msg(mine: thumb, reactions: const [ChatReaction(thumb, 1)])];
    hub.registerThread(t);
    hub.onReactionEvent({'conversation_id': 1, 'message_id': 5, 'reactions': [{'emoji': thumb, 'count': 1}, {'emoji': heart, 'count': 1}]});
    expect(t.messages.single.reactions.length, 2);
    expect(t.messages.single.myReaction, thumb);
    hub.onReactionEvent({'conversation_id': 1, 'message_id': 5, 'reactions': const [], 'my_reaction': null});
    expect(t.messages.single.myReaction, isNull);
    // a replayed chat_message (no my_reaction) does not wipe the counts; a page read for me does replace them
    t.messages.single.reactions = const [ChatReaction(heart, 1)];
    t.messages = chatMergeMessages(t.messages, [ChatMessage.fromJson({'id': 5, 'client_id': 'c5', 'conversation_id': 1, 'reactions': const []})]);
    expect(t.messages.single.reactions, isNotEmpty);
    t.messages = chatMergeMessages(t.messages, [ChatMessage.fromJson({'id': 5, 'client_id': 'c5', 'conversation_id': 1, 'reactions': const [], 'my_reaction': null})]);
    expect(t.messages.single.reactions, isEmpty);
  });

  test('reacting draws at once, the same again takes it back, a refusal puts it back', () async {
    final api = _Api();
    final hub = ChatHub.forTest()..api = api;
    final t = ChatThreadController(1, hub: hub)..messages = [msg()];
    final m = t.messages.single;
    await t.react(m, thumb);
    expect((m.myReaction, m.reactions.single.count), (thumb, 3));
    await t.react(m, thumb);
    expect((m.myReaction, api.sent.last), (null, null));
    api.refuse = true;
    await expectLater(t.react(m, heart), throwsException);
    expect(m.myReaction, isNull);
    expect(m.reactions, isEmpty);
  });

  test('one voice note plays at a time, keeps its place, and the speed carries over', () async {
    final audio = _Audio();
    chatAudioFactory = () => audio;
    ChatVoicePlayer.reset();
    final p = ChatVoicePlayer.instance;
    await p.toggle('a', () async => 'u1');
    audio.at.add(const Duration(seconds: 4));
    await p.toggle('b', () async => 'u2');
    expect((p.playing('a'), p.playing('b')), (false, true));
    expect(p.position('a').inSeconds, 4);
    await p.cycleSpeed();
    expect((p.speed, audio.log.last), (1.5, 'rate 1.5'));
    await p.toggle('a', () async => 'u1');
    expect(audio.log, containsAllInOrder(['play u1 0', 'play u2 0', 'play u1 4', 'rate 1.5']));
    await p.toggle('a', () async => 'u1');
    expect((p.playing('a'), audio.log.last), (false, 'pause'));
    await p.cycleSpeed();
    await p.cycleSpeed();
    expect(p.speed, 1);
  });

  group('recording', () {
    late _Rec rec;
    ChatLocalFile? sent;
    var closed = false;

    Future<void> open(WidgetTester t, {ChatRecorderStart result = ChatRecorderStart.ok, Duration max = kChatVoiceMax}) async {
      rec = _Rec(result);
      sent = null;
      closed = false;
      chatRecorderFactory = () => rec;
      chatAudioFactory = _Audio.new;
      ChatVoicePlayer.reset();
      AppConfig.lang = 'en';
      await t.pumpWidget(layoutHost(ChatVoiceComposer(onSend: (f) => sent = f, onClose: () => closed = true, max: max)));
      await t.pump();
      await t.pump();
    }

    testWidgets('send gives the take with its length', (t) async {
      await open(t);
      await t.pump(const Duration(seconds: 2));
      await t.tap(find.byIcon(Icons.send_rounded));
      await t.pump();
      expect(sent!.durationMs, greaterThanOrEqualTo(500));
      expect(closed, isTrue);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('the bin throws it away', (t) async {
      await open(t);
      await t.tap(find.byIcon(Icons.delete_outline_rounded));
      await t.pump();
      expect((rec.cancelled, closed, sent), (true, true, null));
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('at the limit it stops and waits to be sent', (t) async {
      await open(t, max: const Duration(seconds: 1));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 250));
      }
      expect(rec.stopped, isTrue);
      expect(closed, isFalse);
      await t.tap(find.byIcon(Icons.send_rounded));
      await t.pump();
      expect(sent!.durationMs, 1000);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('no permission: it closes with a notice', (t) async {
      await open(t, result: ChatRecorderStart.denied);
      expect(closed, isTrue);
      await t.pump(const Duration(seconds: 10));
      await t.pumpWidget(const SizedBox());
    });
  });

  testWidgets('the microphone stands in for send only while there is nothing to send', (t) async {
    AppConfig.lang = 'en';
    var mic = 0, send = 0;
    final text = TextEditingController();
    Widget bar() => ChatComposerBar(controller: text, focusNode: FocusNode(), onSend: () => send++, onChanged: (_) {}, onMic: () => mic++);
    await t.pumpWidget(layoutHost(bar()));
    await t.tap(find.byIcon(Icons.mic_rounded));
    text.text = 'x';
    await t.pumpWidget(layoutHost(bar()));
    expect(find.byIcon(Icons.mic_rounded), findsNothing);
    await t.tap(find.byIcon(Icons.send_rounded));
    expect((mic, send), (1, 1));
  });

  testWidgets('reaction chips, menu card, voice player and recording bar fit', (t) async {
    final many = [for (final e in kChatReactions) ChatReaction(e, 128)];
    await expectNoLayoutErrors(t, () => ListView(children: [
          ChatBubble(message: msg(reactions: many, mine: heart), mine: false, onReact: (_) {}, onReactors: () {}),
          ChatBubble(message: msg(reactions: const [ChatReaction(thumb, 1)]), mine: true, tick: ChatTick.read),
          ChatBubble(message: msg(body: null, attachments: const [voice]), mine: true, tick: ChatTick.delivered, voiceUrl: (_) async => ''),
          ChatBubble(message: msg(body: null, attachments: const [voice], id: 6), mine: false, pointerFirst: true, onReply: () {}, onActions: (_) {}, onReactBar: (_) {}),
          ChatBubble(message: ChatMessage(clientId: 'p', conversationId: 1, createdAt: DateTime.utc(2026), senderId: 1, local: [ChatLocalFile(name: 'voice.m4a', path: '/x', durationMs: 3000)], sendState: ChatSendState.sending), mine: true, tick: ChatTick.sending),
          Center(
            child: ChatMessageMenuCard(myReaction: thumb, onReact: (_) {}, entries: [
              (icon: Icons.reply_rounded, label: 'chat_reply'.tr, danger: false, onTap: () {}),
              (icon: Icons.flag_outlined, label: 'chat_report_message'.tr, danger: true, onTap: () {}),
            ]),
          ),
          ChatReactorsList(items: const [ChatReactor(thumb, mine: true), ChatReactor(heart, user: ChatPerson(id: 2, name: 'Abdelrahman Mohamed Ibrahim Abdelaziz El Sayed Abdelrahman'))]),
          ChatRecordingBar(elapsed: const Duration(seconds: 119), levels: const [0.1, 0.9, 0.4], onCancel: () {}, onSend: () {}),
          ChatRecordingBar(elapsed: kChatVoiceMax, stopped: true, onCancel: () {}, onSend: () {}),
        ]));
  });

  testWidgets('the menu opens at the bubble, reacts and closes', (t) async {
    AppConfig.lang = 'ar';
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    String? picked;
    for (final anchor in [const Rect.fromLTWH(10, 8, 200, 40), const Rect.fromLTWH(100, 590, 210, 45), const Rect.fromLTWH(10, 40, 300, 560)]) {
      picked = null;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(layoutHost(Builder(
          builder: (context) => TextButton(
              onPressed: () => showChatMessageMenu(context, anchor: anchor, onReact: (e) => picked = e, entries: [(icon: Icons.copy_rounded, label: 'chat_copy'.tr, danger: false, onTap: () {})]),
              child: const Text('open')))));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      final card = t.getRect(find.byType(ChatMessageMenuCard));
      expect(card.left >= 0 && card.right <= 320 && card.top >= 0 && card.bottom <= 640, isTrue, reason: '$anchor → $card');
      await t.tap(find.text(heart));
      await t.pumpAndSettle();
      expect(picked, heart);
      expect(find.byType(ChatMessageMenuCard), findsNothing);
    }
  });
}
