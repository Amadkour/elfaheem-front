// Layout of the student's assistant parts (Stu1Comm assistant): no overflow at 320x640 / 1400x900, ar / en, text
// scale 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/rag/chat/bot_face.dart';
import 'package:flutter_education_app/features/rag/chat/rag_student_chat.dart';
import 'package:flutter_education_app/features/rag/rag_chat.dart';
import 'package:flutter_education_app/features/rag/rag_chat_sessions.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

RagAnswer _answer({bool done = true}) => RagAnswer.fromJson({
      'id': 1,
      'state': done ? 'done' : 'running',
      'stage': 'write',
      'question': 'When is my next maths exam, and how many lessons are left before it? ' * 2,
      'found': true,
      'generator': 'llm:x',
      'answer': 'Your next exam is **Unit 2** on Thursday[1] with three lessons left: logarithmic functions, their rules and exponential equations.[2]\n\n1. First rule: log(xy) = log x + log y\n2. Second rule',
      'answer_partial': done ? null : 'Writing the first words of a long answer that keeps going on',
      'citations': [
        {'n': 1, 'document_id': 3, 'title': 'A very long source title that keeps going past the width of a phone ' * 2, 'section': ''},
        {'n': 2, 'document_id': 4, 'title': 'Maths 2, lessons'},
      ],
      'tool': {'name': 'my_schedule', 'data': <String, dynamic>{}},
      'actions': [
        {'page_id': 'calendar', 'label': {'ar': 'افتح جدولي بالكامل في التطبيق', 'en': 'Open my whole schedule in the app'}},
        {'page_id': 'home.student/my_courses', 'label': {'ar': 'دوراتي', 'en': 'My courses'}},
      ],
    });

void main() {
  setUp(() => AppConfig.lang = 'en');

  testWidgets('answer, writing answer and the face', (t) async {
    await expectNoLayoutErrors(
      t,
      () => ListView(padding: const EdgeInsets.all(16), children: [
        RagStudentAnswer(answer: _answer(), onRate: (_) {}, onFollowUp: (_) {}),
        RagStudentAnswer(answer: _answer(done: false)),
        const BotFace(size: 104),
      ]),
    );
  });

  testWidgets('composer and the chats panel', (t) async {
    final c = TextEditingController();
    final items = [
      for (var i = 0; i < 4; i++)
        RagConversation(id: i, title: 'A conversation title that is long enough to wrap onto a second line ' * 2, lastAt: DateTime.now().toUtc(), turns: i),
    ];
    await expectNoLayoutErrors(
      t,
      () => Column(children: [
        Expanded(child: RagSessionsPanel(student: true, items: items, currentId: 1, onOpen: (_) {}, onNew: () {}, onClose: () {})),
        RagStudentComposer(controller: c, onSend: () {}, onChats: () {}),
      ]),
    );
  });
}
