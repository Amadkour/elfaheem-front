# Learning hubs, the app side: what to call from which screen

Everything is in `lib/features/hubs/`, one file per area; payload details are in `../back/docs/hubs/api_*.md`. Models
never throw on a missing field. Errors: `apiErrorText(ApiException.from(e))` has a text for every new code
(`hubErrorText`; an import row's `why`: `contentWhyText`). Texts of the server are `HubText` (`.text` = the app's language).

| File | Holds |
|---|---|
| `hubs_json.dart` | `hubInt/hubStr/hubMap/hubMaps/hubUtc`, `HubText`, `HubPage<T>` |
| `games_hub.dart` | `GamesHubApi`, `GameHubs`, `GameHubMix`, `GameHubSkill`, `GameLadder`, `GameUpgrade`, `V4DrawHub` |
| `quran_hub.dart` | `QuranHubApi`: text, switch, plans, today, tests, progress |
| `reminders_hub.dart` | `RemindersHubApi`: the daily reminder, the Learn notes |
| `nahw_hub.dart` | `NahwHubApi`: path, rule, level test, review |
| `packages_hub.dart` | `PackagesHubApi`, `PackageHubInfo` (= `TeacherPackage.hub`) |
| `private_religion.dart` | `ReligionApi`, `religionSignUpFields` |
| `question_report.dart` / `_api.dart` | `showHideQuestion` (students) / the calls, `QuestionReportsAdminApi` |
| `admin_content.dart` | `AdminContentApi`: five banks, import, history, hub switches |
| `sources_page.dart` | `openSourcesPage`, `QuranSourceLine` |
| `hub_links.dart` | where a `question_report` notification opens |

## Games (U1, U2)
- Hubs home: `GamesHubApi().hubs()`. Quran hub: `hub.needsSwitch` → offer `QuranHubApi().saveHub(enabled: true)`.
- Start: `mix(hub, level:, rounds:)`. Each round is a `V4Draw`: `GameSession.fromDraw(d.raw)`, play on `d.gameId`.
- One level: `GamesV4Api.draw(id, ladder: true, level:)`; `d.ladder` (null = in order), `d.upgrades['gun']` (1-3, shooter).
- Finish: `GamesV4Api.play(…, picked:, shownIds:)`; the result has `skill` (`levelUp`), `upgradesUnlocked`, `upgrades`.
  `V4PlaySubmission.of(session, gameId:)` builds the whole play (`picked`, the trace counted in it, `shown_ids`, the total).
- Which question is next is `session.deck` (`core/game_deck.dart`). A template never counts by itself: `s.next(i)` (-1 = the
  end), `s.onLeave` (go on without an answer: the question was hidden); a game that plans ahead: `s.show(i)`, `s.replan(…)`.
- A hub on screen: `openGameHub` (`learner/game_hubs.dart`: switch, level sheet, mix), `HubMixPage` (`learner/hub_mix_page.dart`).
- Links: `AppNavigator.openModule('games_hub', kind: 'culture')` sets `requestedGameHub`: the games home opens it, then
  clears it.
- The five hub templates are registered (`templates/register_all.dart`) and the app sends `v=5` (`kGamesAppVersion`).
  `quiz_rush` plays on its own `RushSession`: its clock is fractional, starts half full and stands still between questions.
- Keys (U8): a widget the player presses is a `StageTap`, or a `StageFocus` round one that has its own tap, inside `StageFrame`
  (`bases/stage_keys.dart`): `digit:` = its number key, `enter: true` = pressed by Enter while nothing is marked. A Flame game reads `GameInput`.
- Sound (U8): `GameFeedback.muted` is the effects only, `musicOn` the music; a game with its own effects asks `soundAllowed()`
  and plays through `gameEffectVoice(asset)`. `kRetiredEngines` (classic `memory`) are not offered, but old levels still open.

## Quran (U3a, U3b)
- Reader: `surahs()`, `surah(n, from:, to:, reciter:)`, `page(p)`, `juz(n)`. Show `text` / `words` exactly as sent, the
  passage's `basmala` above an ayah with `basmala: true`, and a `QuranSourceLine` on every screen with text.
- Switch and reminder choices: `hub()` / `saveHub(…)`. Never keep the state anywhere (see the file header).
- Plans: `plans()`, `createPlan`, `updatePlan`, `deletePlan`. Today: `today()`, `learned(refs)`.
- Tests: `drawTest(QuranTestScope.due() | .today() | .plan(id) | .range(…) | .ayat(…))` → `submitTest(token, {key: answer})`.
  Never show `question.key` (it can name the answer). Progress: `progress()` (`.base` = the old `QuranProgress`).
- Reminder: home card = `HubReminder.from(home['reminder'])`, no request; Quran page = `RemindersHubApi().next()`; `seen(id)`
  once it was shown. Learn: `surahNotes(n)` / `pageNotes(p)`.
- Verse Builder and Growing Tree play `unit: "ayah"` (`test/games/hubs_base_test.dart`).

## Grammar (U5)
- `path(band:)`, `rule(key)`. A lesson's examples and mistakes: `NahwLesson.extras`.
- Test: `drawTest(levelId, band:)` → `q.toExercise()` for the existing exercise widgets → `q.answer(response)` →
  `submitTest`. Result page: `q.toExercise(expected: r.expected, explanation: r.explanation)`.
- Review: `review()` / `review(ruleKey:)` / `review(questions: false)` for a badge; `submitReview`.

## Teachers and packages (U6)
- Read `package.hub.full` and `hub.seatsLeft` (null = say nothing), never `seatsTaken`: it is 0 for a learner, so
  `TeacherPackage.seatsLeft` is wrong there. `isFull` / `isClosedFull` already follow the server.
- Wizard: add `packageHubBody(areaId:, arrangeWithStudent:, showPhone:)` to the body. Search: `find(areaId:)`.
- "Contact the teacher": `contact(id)` → `canChat` + `conversationId`, `phone`. Retry after a declined card:
  `hub.retryPayment`. `my_enrollment.status` may be `refund_due`. Teacher card: `teacherFromPrice(json)`.

## Profile and sign-up (U4)
- `ReligionApi().consent()`, show it, then `save(value, consentVersion: consent.version)`; `withdraw()`. The value stays
  in the widget. `asked: false`, `religionOff()`, "view as": no field. Sign-up: spread `religionSignUpFields(value, consent)`.

## Any question (U1, U2, U3a, U5)
```dart
if (canHideQuestions(context)) …                        // student, switch on
final h = await showHideQuestion(context, QuestionRef.game(item.id)); // .nahw(id) · .quran(key) · QuestionRef(q.source, q.ref)
if (h != null) { /* drop every h.refs from the round */ }
```
In a v4 game the shell does it (pause sheet, and the bar on a wide window) through `session.hide(ids)`. The offline pools on the phone are updated by the call.

## Admin (U7)
- `AdminContentApi().list/one/create/update/remove/check/review/template/import(ContentBank.x, …)`, `revisions()`,
  `revert(id)`, `hubs()` / `setSwitches({…})`; `QuestionReportsAdminApi().list/detail/decide`.
- Fill in `questionReportPage(id)` in `hub_links.dart`: the alert's tap then opens the report.
