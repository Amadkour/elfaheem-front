// Plain-value data for the course projects' workspace tests (F4): a published group project with a team of four, a
// fake API holding the team's files, and a long Arabic + English markdown document with every block the renderer
// draws (and some it must refuse to interpret).
import 'package:flutter_education_app/features/courses/projects/prj_api.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';

const wsMembers = [
  PrjMember(id: 1, name: 'عبد الرحمن محمد السيد الشربيني', role: 'leader'),
  PrjMember(id: 2, name: 'Mariam Abdelrahman Khalil'),
  PrjMember(id: 3, name: 'يوسف'),
  PrjMember(id: 4, name: 'Nour'),
  PrjMember(id: 5, name: 'سارة أحمد'),
];

PrjMeUnlocked wsMe({
  List<String> kinds = const ['python', 'document'],
  PrjStatus status = PrjStatus.published,
  bool team = true,
  String? submitBlock,
  DateTime? due,
}) =>
    PrjMeUnlocked(
      project: PrjProject(
        id: 7,
        courseId: 3,
        title: 'مشروع تحليل بيانات الطقس في محافظات مصر خلال عشر سنوات باستخدام بايثون',
        status: status,
        mode: PrjMode.group,
        workspaceKinds: kinds,
        dueAt: due ?? DateTime.utc(2026, 12, 30, 18),
        attachments: const [
          PrjAttachment(id: 11, name: 'chart.png', mime: 'image/png', size: 120000),
          PrjAttachment(id: 12, name: 'brief.pdf', mime: 'application/pdf', size: 900000),
        ],
      ),
      team: team ? const PrjTeam(id: 9, number: 2, name: 'الفريق الأزرق', members: wsMembers) : null,
      workspaceKinds: kinds,
      canSubmit: submitBlock == null,
      submitBlock: submitBlock,
      dueEffective: due ?? DateTime.utc(2026, 12, 30, 18),
    );

const wsPython = '''import sys

def mean(values):
    """The average of a list."""
    return sum(values) / len(values)  # a comment

if __name__ == "__main__":
    data = [int(x) for x in sys.stdin.read().split()]
    print("المتوسط:", mean(data), 42, 3.14)
''';

const wsMarkdown = '''# تقرير المشروع

## المقدمة

هذا **تقرير** عن *بيانات* الطقس مع `كود` قصير و~~نص محذوف~~.

This paragraph is in English and reads left to right, with a [safe link](https://alfheemacademy.com) and an
[unsafe one](javascript:alert(1)) and [mail](mailto:team@example.com).

<script>alert("x")</script>

<img src=x onerror=alert(1)>

- عنصر أول
- عنصر ثانٍ
  - عنصر داخلي
- [x] مهمة منجزة
- [ ] مهمة باقية

1. الخطوة الأولى
2. الخطوة الثانية

> اقتباس من مرجع.

```python
print("hello")  # a code block that is wider than a phone is, it scrolls sideways instead of overflowing the page
```

| المحافظة | الحرارة | Rain |
| --- | --- | --- |
| القاهرة | 35 | 0 |
| الإسكندرية | 30 | 12 |

![الرسم](attachment:11)

![remote](https://evil.example/x.png)

---
''';

FakePrjApi wsApi({Map<String, String>? files, PrjMe? me}) {
  final api = FakePrjApi(meAnswer: me ?? wsMe());
  api.store.addAll(files ?? {'main.py': wsPython, 'utils/helpers.py': 'def f():\n    return 1\n', 'report.md': wsMarkdown});
  for (final p in api.store.keys) {
    api.revs[p] = 3;
  }
  return api;
}
