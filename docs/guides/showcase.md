# Projects showcase «معرض المشاريع» (D-2740 – D-2749)

The best student projects of an organization, at faculty (`Organization`), department (`OrgProgram`) and year-group
(`OrgMember.academic_level`) level. Plan: `D:/platform/SHOWCASE_PLAN.md`; API contract: `D:/platform/SHOWCASE_CONTRACT.md`
(the same sections are in back `FLUTTER_API_CHANGES.md`). Backend: `../back/features/org/showcase/`, models
`data/showcase_models.py`, migration `0252_org_showcase` (+ `0253_showcase_help`).

## Files (`lib/features/org/showcase/`)

| file | what |
|---|---|
| `sc_models.dart` | every parser (cards, project page, home, mine, board, highlights, settings, filter ↔ query, team line, tracker) |
| `sc_api.dart` | `ScApi`, `RemoteScApi` (member `/org/public/{org}/showcase`, staff `/org/orgs/{org}/showcase`), `FakeScApi` |
| `sc_texts.dart` | error codes (`scCodeTexts`, last map of `orgErrorText`), award / status / event labels |
| `sc_vitrine_page.dart` | the main page: ONE `GET /home`; hero, featured row, «الأقسام / الفرق» shelves, «مشاريعي», «تنظيم المعرض» |
| `sc_browse_page.dart` | grid + filters + infinite scroll; `ScSplitView` ≥ 1100 px |
| `sc_project_page.dart` | the project page (like, save, share `https://alfheemacademy.com/app/sc/<org>/<pid>`, edit, withdraw consent) |
| `sc_cards.dart`, `sc_media_view.dart` | cards, shelves, featured row; images / PDF / video |
| `sc_submit_wizard.dart`, `sc_media_upload.dart`, `sc_consent_card.dart` | «أضف مشروعك» (draft per step), uploads, consent |
| `sc_mine_page.dart` | «مشاريعي»: consents, my projects with the tracker, «بانتظار اعتمادي», saved |
| `sc_curation_page.dart`, `sc_highlights_editor.dart`, `sc_settings_sheet.dart` | «تنظيم المعرض»: board, front + awards, settings |
| `sc_routes.dart` | the pages built from plain values; the ONE deferred part (`deferredSc*` in `deferred_screens.dart`); `ScLiveReload` |
| `sc_wiring.dart` | eager plug-in points: `scEnabled`, `scAcademicSubs`, `scMemberPills`, `scOpenLink` |

## Entry points

- Org dashboard «الأكاديمي»: `showcase_front` «معرض المشاريع» (everyone with the dashboard) and `showcase` «تنظيم المعرض»
  (curators: `showcase: approve` org-wide or in a department; settings only org-wide). `orgSubPage('academics',
  'showcase')` → the board.
- Member dashboard «دراستي»: «معرض المشاريع».
- AppNavigator: `showcase` / `org_showcase` (+ `targetId` or `data.project_id`, `data.focus`): `consent` / `endorse` →
  «مشاريعي», `review` → the board, else the project page. The inbox opens `{type: showcase}` and `{type: org_tab}`.
- URL: `/sc/:orgId/:projectId` (AppRoutes `org.showcase_project`).

## Rules

- Hidden names never travel: a hidden member arrives masked (`hidden: true`, «عضو في الفريق»); the card only has
  `team.names` and the count. Never add a student code, e-mail, phone or GPA to a payload or a screen.
- Every state change sends the project's `version` (409 `stale_version` / `already_decided` → reload).
- Live: `showcase_updated {org_id, project_id}` reloads the main page, «مشاريعي» and the board (no timers).
- The homes gain no request: consents / endorsements reach people through `/me/inbox`, reviews through the org
  dashboard tasks and `/me/attention` (`org.academics`).
- Kill switches: `org.showcase` (org-manageable), `org.showcase.video`, `org.showcase.public` (Phase 3).

## Tests

- `test/contract/showcase_payloads_test.dart` — the parsers over real dumps (`../back/tests/contract/dump_payloads.py
  showcase_core showcase_curation showcase_media showcase_privacy`, `FRONT_DIR=<this checkout>`).
- `test/org/showcase_models_test.dart`, `showcase_wizard_test.dart`, `showcase_curation_test.dart`;
  `test/ui/showcase_layout_test.dart`, `showcase_submit_layout_test.dart`, `showcase_curation_layout_test.dart`.
- Backend: `tests/org_v2/e2e_showcase_core.py`, `_privacy`, `_media`, `_curation` (SQLite `DATABASE_URL` per script).
