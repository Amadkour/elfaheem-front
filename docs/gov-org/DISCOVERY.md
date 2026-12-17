# Gov-org — Phase 0 discovery

Date 2026-12-16. Branch `feature/gov-org` in both repositories, cut from `origin/production`
(front `dab932554`, back `6bdcd683`). Worktrees: front `nextbrain-front/_wt/gov-front`, back `back/_wt/gov-back`.
Read-only pass: nothing but the three documents in this folder was written.

Path shorthand: **F:** = the front worktree (Flutter), **B:** = the back worktree (FastAPI).

**Headline.** The spec's Part A is not green-field here. NextBrain already ships, in production, a tenant
(`organizations`, a tree), units (`org_departments` with a `kind`), a template catalog with a setup wizard
(Institutions S1–S5 + v2), heads and acting heads, dean / vice-dean system roles, a unified request item with routing,
chains, SLA, delegation and forwarding (Governance, D-057), councils with sessions, agenda, weighted votes and minutes,
a registrar, timetables, advising, a student file, onboarding with documents, an append-only audit log and Postgres
row-level security. The work is therefore **extension**, and every phase below names the existing owner it extends.
No blocking conflict was found (section 6).

---

## 1. Stack map and baseline

### 1.1 Stack

| Topic | Front (F:) | Back (B:) |
|---|---|---|
| Language / framework | Dart ≥ 3.10, Flutter 3.47.7 stable; Android, iOS, Web (served under `/app/`) | Python 3.12, FastAPI, modular monolith (`main.py`, `features/`, `data/`) + 3 services from the same image: Exam Engine (`exam_engine/`, schema `exam`), RAG (`rag_service/`, schema `rag`), model hub (`modelhub/`) |
| Package manager | `pub` (`pubspec.yaml` / `pubspec.lock`) | `pip` (`requirements.txt`, `-dev`, `-bench`, `-train`); local venv `back/.venv312` |
| Database / ORM / migrations | device: `sqflite` (offline sync), secure storage | PostgreSQL 16 (pgvector image), SQLAlchemy (sync `Session`), **Alembic**, three chains: core `migrations/versions/` (head `0236`), `exam_engine/migrations/` (head `exam_0017`), `rag_service/migrations/` (head `rag_0022`). Idempotent helpers `migrations/helpers.py` |
| Tenancy | `AppModeController` (org / personal mode), `OrgSession` | `organizations` tree (`parent_id`, `path`), `org_ctx(module, action)` RBAC, Postgres RLS (`data/tenancy.py`, app role `nextbrain_app`), `live_member()` |
| API style | `ApiClient` (Dio singleton): token rotation, body encryption envelope, cert pinning, `ApiException` | REST JSON under `/api/v1/…`; org staff `/api/v1/org/orgs/{org_id}/…`, members `/api/v1/org/public/…`; errors `{code, message (ar), message_en}`; internal service routes `/internal/v1/…` with single-use tokens |
| State | `provider` (`lib/core/providers.dart`), `BaseProvider.run`, singletons (`XService.instance`) | — |
| UI kit / tokens | `lib/design/` (D-180): `app_kit.dart`, `app_tokens.dart` (spacing, radius, motion, type roles, `AppWidth`), `context.colors` (server-driven theme), `AppShell` | — |
| RTL / i18n | Arabic default, English second. Two mechanisms: `assets/translation.json` (`'key'.tr`, 13 k entries) and, in org screens, inline `t(ar, en)` (`admin_common.dart`); `countText` plurals; `AppTime` dates; `DirIcons` | bilingual error texts next to each code (`registrar_text.py`, `orgErrorText` mirror in the app) |
| File storage | `file_picker`, `image_picker`, `showAppImageCropper` | MinIO (S3): public buckets + **private storage** with short-lived presigned links (`features/storage/private_storage.py`; governance `attachments.py` is the seam the e2e replaces) |
| Background jobs | — | APScheduler ticks in `features/platform/scheduler_service.py` (`_governance_tick`, `_registrar_tick`, `_onboarding_tick`, `_advising_tick`, …), Celery (`services/jobs/`), DB job queues (`mlops/jobqueue.py`), outbox → Redis stream `nb:events` |
| Notifications | FCM + local notifications, in-app bus `LiveEvents`, ONE SSE stream `GET /me/events`, badges `GET /me/attention`, unified inbox `GET /me/inbox`, action inbox `GET /me/action-inbox` | `features/notifications/` (`notification_service`, `fcm_push_service`, `email_service`, `live_update_service`, `attention_service`); governance `notify.py` (grouped notices, optional e-mail) |
| PDF / print | `package:pdf` + bundled Arabic fonts (Tajawal, Bahij, `uiNotoNaskh`), hand-written xlsx / docx on `archive` 4; **Export Studio** (`lib/design/export/`), **Export Hub** designer (`lib/design/export_hub/`) | reportlab + openpyxl + `arabic_reshaper` / `python-bidi`; server renders scheduled exports (`features/exports/`), certificates (`features/certificates/`, public `GET …/verify/{token}`) |
| Feature flags | `AppConfig.disableList` (hide list from the theme response), `ParentComponent(featureKey:)`, `OrgsGate` | `features/platform/feature_catalog.py` (keys), `feature_policy.py` (platform ∪ org ∪ country OFF layers — every layer can only hide), `org_platform_prefs`, `module_settings` (rule flags platform ← country ← org), master switch `orgs_enabled` |
| Tests | `flutter_test` unit + widget; harnesses `FakeApi`, `expectNoLayoutErrors`, contract snapshots, a11y guidelines, goldens (`test/visual`, not CI) | no pytest: standalone scripts (`tests/org_v2/` 327 files, `tests/exam_engine/`, `tests/rag/`, `tests/mlops/`, `tests/ops/`), harness = top of `e2e_org_v2.py` (in-memory SQLite, stub auth `as_(uid)`) |
| CI | `.github/workflows/ci.yml`: analyzer gate, suites below, `flutter build web --release`, landing build, gitleaks | `ci.yml`: ruff, import-linter, async-route lint, naive-clock lint, bandit, mypy (listed modules), `tests-sqlite`, `tests-postgres` (also migrates empty DB → head → down to 0003 → head) |
| Config | `--dart-define=API_BASE_URL=…`, Firebase Remote Config, server theme | `config.py` `Settings` (env), `.env.*`, `APP_ENV` |

### 1.2 Baseline before any change

| Check | Command | Result |
|---|---|---|
| Front analyzer (type-check + lint, the CI gate) | `bash D:/platform/hubs_lock.sh flutter analyze --no-fatal-infos --fatal-warnings` | exit code **0**: 0 errors, 0 warnings, 663 info lints (allowed). Ran 1 015 s |
| Front CI suites | `bash D:/platform/hubs_lock.sh flutter test test/org/ test/export/ test/ui/ test/auth/ test/access/ test/admin/ test/perf/ test/contract/ test/chat/ test/sync/ test/games/` | exit code 1: **10 329 passed, 21 skipped, 4 failed** (one of the four is a file that does not compile). Ran 105 min |
| Back, representative subset (SQLite per script, `PYTHONUTF8=1`, `back/.venv312/Scripts/python`) | see 1.3 | **30 of 30 scripts passed** |

Front failing tests at baseline (every one predates this work; none is in gov-org scope):

| # | Test | Reason |
|---|---|---|
| 1 | `test/org/proctor_report_test.dart` (whole file, does not load) | compilation: `proctorCompanionBadgeText` / `proctorCompanionLossText` not found (the test is ahead of `lib/` on `origin/production`) |
| 2 | `test/perf/deferred_tap_guard_test.dart`: "no direct loadLibrary() call" | `lib/features/home/student/dashboard/dashboard_screen.dart` calls `loadLibrary()` directly |
| 3 | `test/ui/master_detail/master_detail_a11y_test.dart`: "the detail panel (a student, then a course drilled from it)" | a11y guideline failure in the master-detail panel |
| 4 | `test/ui/t1_wizard_layout_test.dart`: "edit mode: the review with every \"More options\" card open lays out" | layout failure in the course wizard review |

A gov-org phase is green when the same command shows no failure other than these four.

### 1.3 How back tests run, and what was run

> Phase 1 (2026-12-16): the full back run of Q-20 is still owed by the lead. Found while checking 0238: the full Postgres
> round trip (down to `0003` and up) fails on the base already (`package_payments`, Q-21); `0238 ⇄ 0237` is clean.

```bash
cd back/_wt/gov-back
PYTHONUTF8=1 APP_ENV=test DATABASE_URL="sqlite:///<scratch>/<name>.db" \
  D:/platform/nextbrain/back/.venv312/Scripts/python tests/org_v2/<script>.py   # prints "ALL N CHECKS PASSED"
```

Run for this baseline (30 scripts): `e2e_org_v2`, `e2e_governance`, `e2e_councils`, `e2e_gov_requests`,
`e2e_gov_workflow`, `e2e_institutions_s1 … s5`, `e2e_institutions_v2_p1 … p6`, `e2e_teacher_workspace`,
`e2e_registrar`, `e2e_student_status`, `e2e_student_requests`, `e2e_students_file`, `e2e_onboarding_a`,
`e2e_advising_foundation`, `e2e_rbac_hardening`, `e2e_grade_cam`, `e2e_feature_guide`, `e2e_export_platform`,
and from `tests/exam_engine/`: `e2e_mark_sessions`, `e2e_mark_templates`, `grade_log_unit`.

| Script | Checks | | Script | Checks |
|---|---|---|---|---|
| `e2e_org_v2` | 72 | | `e2e_institutions_v2_p6` | 78 |
| `e2e_governance` | 324 | | `e2e_teacher_workspace` | 73 |
| `e2e_councils` | 234 | | `e2e_registrar` | 85 |
| `e2e_gov_requests` | 253 | | `e2e_student_status` | 251 |
| `e2e_gov_workflow` | 183 | | `e2e_student_requests` | 177 |
| `e2e_institutions_s1` | 123 | | `e2e_students_file` | 106 |
| `e2e_institutions_s2` | 135 | | `e2e_onboarding_a` | pass (own summary line) |
| `e2e_institutions_s3` | 109 | | `e2e_advising_foundation` | 176 |
| `e2e_institutions_s4` | 172 | | `e2e_rbac_hardening` | 4 |
| `e2e_institutions_s5` | 71 | | `e2e_grade_cam` | 71 |
| `e2e_institutions_v2_p1` | 128 | | `e2e_feature_guide` | 38 |
| `e2e_institutions_v2_p2` | 114 | | `e2e_export_platform` | 309 |
| `e2e_institutions_v2_p3` | 68 | | `e2e_mark_sessions` (engine) | 12 |
| `e2e_institutions_v2_p4` | 107 | | `e2e_mark_templates` (engine) | 10 |
| `e2e_institutions_v2_p5` | 100 | | `grade_log_unit` (engine) | pass |

All 30 exit 0. No failure to list.

**Not run** (recorded so nobody assumes otherwise): the other ~300 `tests/org_v2` scripts, the rest of
`tests/exam_engine`, all of `tests/rag`, `tests/mlops`, `tests/ops`, `tests/marksheet`, every PostgreSQL-only test
(`rls_postgres.py`, `registrar_race.py`, `pg_*`, `spec_auth/tenancy/seats.py`, the migration round trip), and the back
static checks (ruff, import-linter, bandit, mypy, the two lint scripts). They must be run once per merge by the lead;
gov-org phases run the scripts covering the code they touch plus the new `e2e_govorg_*` scripts.

### 1.4 Can migrations roll back?

Yes. All 185 core revisions define `downgrade()` (checked: none lacks it); downgrades drop only what the revision
created (`drop_table_if_present`, `drop_column_if_present`, `refuse_downgrade_if_rows` where data would be lost). CI's
`tests-postgres` job migrates an empty database to head, down to `0003`, and up again, so **every new gov-org revision
must survive that round trip**. Rules that bind us: a schema change = a new revision **and** the model change (the e2e
harness builds its schema from the models with `create_all`, not from migrations); revisions are idempotent; Postgres-only
DDL is guarded with `is_postgres()`. Next free core revision: `0237`.

### 1.5 End-to-end framework situation

There is **no browser-level E2E framework in the project or in CI**: no `integration_test/` folder, no Playwright
dependency. "Real-app checks" in earlier jobs were ad-hoc Playwright scripts written per job against a profile web
build on the local stack (`docs/learning-hub*/QA_*.md`, `docs/student-lifecycle/PROGRESS.md`), kept out of the
repository. Journeys today are covered at two levels: back e2e scripts through the real API, and Flutter widget tests
over `FakeApi`.

Choice for E4 "Journeys" (recorded as the spec asks): **Flutter's own `integration_test` package** (an SDK
`dev_dependency`, so it adds nothing to `pubspec.lock` beyond the SDK entry and never enters the production bundle),
driven on Chrome against the local dev stack with the demo organization, in Arabic RTL. It is added in Phase 1 with
E2E-1 and is not a CI suite until the lead decides (it needs the back stack running). Until then each journey also
exists as (a) one back script `tests/org_v2/e2e_govorg_journey_<n>.py` and (b) one widget-level journey test over
`FakeApi`, both of which do run in CI. See OPEN_QUESTIONS Q-12.

### 1.6 Current landing page and navigation

- Initial route: `MyAuthProvider.homeRoute` (`F:lib/main.dart`): platform admins → `/admin_dashboard`; `teacher`;
  `parent`; `org-admin` / `org-staff` → `/org_dashboard`; students → `/dashboard`. A student of an organization
  reaches `/org_member` (`org_member_dashboard.dart`).
- `/org_dashboard` = `OrgDashboardScreen` → `TeacherWorkspace` (`F:lib/features/org/workspace/ws_shell.dart`): at most
  five tabs (Overview · Management · Membership · Pinned · Alerts · Profile; admins get an Organization tab), sections
  registered in `OrgTabs.sections`, every page under `OrgPageHeader` (title · one primary action · refresh · calendar ·
  bell · context switcher).
- Every dashboard is `AppShell` over `DashboardItem`s with lazy tabs; deep links go through `AppNavigator`.
- **Decision (UX-R3):** the «الكلية» role home does **not** replace the host home. It is one new entry in the
  organization shell (a section / tab for staff, a tile on `org_member_dashboard` for students), shown only when the
  organization has gov-org enabled.

---

## 2. Domain map

| Domain | Back (B:) | Front (F:) |
|---|---|---|
| Users, types | `data/models.py` `User` (`UserRole`: student, teacher, admin, super-admin, developer, parent, org-admin, org-staff); `user_identity_values` + `identity_fields` (national ID, academic ID — `data/identity_models.py`); encrypted private values `features/profiles/private_values.py` (`helpers.pii`, `PII_KEY`) | `lib/features/auth/`, `lib/features/profile/` |
| Authentication | `features/auth/` (rotating refresh tokens, OTP, MFA, biometric, throttles, `view_as`) | `lib/core/api_client.dart`, `token_storage.dart` |
| Tenant | `Organization` (`data/models.py:3067`): `parent_id`, `path`, `type` (faculty default; university, institute), `status` pending → approved ⇄ suspended / rejected, `settings` JSON, `perm_version`, `study_system`; sub-orgs module `sub_orgs` | `OrgSession` (`org_providers.dart`), `AppModeController` |
| Membership | `OrgMember` (`role` per org, live window `starts_at`/`expires_at`, `program_id`, `academic_rank`, `student_code`, `experience_level`); `features/org/core/membership.py` `live_member()` | `org_people_page.dart`, `workspace/ws_people.dart` |
| Roles / permissions | `features/org/core/org_service.py` (`org_ctx`, `ctx.require`, `audit()`), `org_catalog.py` (`MODULES` × `ACTIONS`, `SYSTEM_ROLES` incl. `dean`, three `vice_dean_*`, `council_secretary`, `dept_head`, `dept_staff`, `viewer`; `CONFLICT_RULES`); tables `org_roles`, `org_role_assignments` (dated, per department), `org_user_grants` (allow / deny, expiring) | `org_access_page.dart`, `org_effective_access.dart` |
| Units | `OrgDepartment` (`data/org_models.py:71`): `kind` service · scientific · council · office · custom, `parent_id`, unique `code`, `template_key`, `core`, `audience`, `features`, `program_id`, `council_id`, `is_active`; team `OrgDeptMember` (`is_head`, `acting`, `title`, `vote_weight`); joined members `OrgUnitMember`; join policies | `org_departments_page.dart`, `org_department_dashboard.dart`, `governance/gov_entities_page.dart` |
| Institution catalog + wizard | `features/org/core/institutions.py` (`TEMPLATES`: 17 templates with default request types, `apply_templates` idempotent, minimum set, core units, `seat_head`, `cover_headless`, `repair_heads`, wizard state / readiness / launch, health checks), `api/org_institution_router.py`; migrations 0085–0093 | `org_institutions.dart`, `org_institution_wizard.dart`, `org_institution_roadmap.dart`, `org_institution_health.dart`; contracts `docs/institutions/CONTRACT_S1…S4.md`, `PLAN.md`, `V2_PLAN.md` |
| Requests / complaints (Governance, D-057) | `data/governance_models.py`: `org_work_categories` (request type), `org_work_items` (THE item), `org_work_routes`, `org_work_events` (timeline), `org_work_delegations`, `org_work_beneficiaries`, `org_work_attachments`, `org_work_escalations`, `org_form_assignments`, `org_work_saved_filters`; services `features/org/governance/` (`items`, `routing`, `chain`, `forwarding`, `auto_routing`, `escalation`, `beneficiary`, `attachments`, `delegation`, `notify`, `attention`, `action_inbox`, `journey`, `faculty`, `jobs`); legacy `org_complaints`, `org_forms`, `org_form_responses` mirrored into the item | `lib/features/org/governance/` (26 files, `gov_*`), contract `docs/backend/governance-spec.md`; `needs_my_action_page.dart` |
| Councils | `org_councils` (settings as data: quorum, majority, tie rule, deadlines, holidays, auto agenda, chair, secretary, meeting mode), `org_council_sessions`, `org_council_agenda_items` (`decision_no`, weighted `tally`, `coi_user_ids`), `org_council_votes`, `org_council_reminders`; `councils.py`, `council_meetings.py`, `councils_setup.py`, `decision_templates.py` | `gov_councils_page.dart`, `gov_council_settings.dart`, `gov_session_screen.dart`, `gov_my_votes.dart`, `gov_councils_setup.dart` |
| Academic structure | `OrgProgram` (academic department / programme, `system_type`), `OrgProgramCourse`, `OrgCourse` (`code`, `program_id`, `term_id`, credit and contact hours, `eligible_staff`), `OrgTerm`, `OrgCourseRun`, `OrgCoursePrereq`, levels (`academic_levels.py`), `OrgStudentAcademic` | `org_academic_pages.dart`, `org_levels_pages.dart`, `org_courses_page.dart`, `org_program_form.dart` |
| Registrar | `data/registrar_models.py`: `org_sections`, `org_registrations` (registration + grade + transcript row), `org_decisions`; `features/org/academic/registrar/` (`policy.py` pure rules from `settings.registrar`, `service.py`, `jobs.py`, `traditional.py`, `consent.py`, `allocation.py`) | `org_registrar.dart`, `org_registrar_member.dart`, `org_registrar_staff.dart`, `org_registrar_midterm.dart` |
| Timetable + rooms | `OrgSchedule`, `OrgScheduleSlot`, `OrgPeriod`, `OrgRoom` (kind, capacity, building, code, capabilities), `OrgAvailability`, `OrgCourseLoad`, runs / revisions / member copies / occurrences, `OrgExamSchedule` + `OrgExamSlot`; `features/org/schedule/` (CP-SAT + heuristic + independent validator, ladder, autopilot, remedies) | `org_schedule_*.dart` (20 files), `org_timetable_*.dart` |
| Advising (D-289) | `data/advising_*.py` (31 `adv_*` tables: assignments, flags, notes, plans, appointments, requests, accommodations, warning, analytics), `features/org/advising/` | `lib/features/org/advising/`, guide `docs/guides/advising.md` |
| Student lifecycle + student file | `data/student_lifecycle_models.py` (`org_student_status_events`, `org_student_flags`, `org_student_asks`, `org_transfer_credits`), `features/org/students/` (`status.py`, `file.py`, `requests.py` — lifecycle requests ARE governance items, `rules_engine.py`, `access_log.py`, `timeline.py`) | `lib/features/org/students/`, `docs/student-lifecycle/` |
| Onboarding (admission / appointment) | `data/onboarding_models.py` (`org_member_types`, `org_onboarding_cases`, `org_case_documents` with verify / reject / waive / defer, `org_case_events`, import batches), `features/org/onboarding/` | `lib/features/org/onboarding/`, `docs/onboarding/` |
| Teacher org workspace | `features/org/dashboards/teacher_workspace.py`, `org_search.py`, `org_tasks.py`, `org_insights.py` | `lib/features/org/workspace/`, `org_command_palette.dart` |
| Course library ("bookcase") | `features/library/library_saves.py`, `data/library_models.py`; department documents `org_materials` | `lib/features/home/student/library_cabinet_page.dart`, `library_saves.dart` |
| Roadmap | course roadmap + recommendations (D-120, personal courses only); institution setup roadmap (`institutions.roadmap_stages`); member journey (`governance/journey.py`) | `lib/design/app_roadmap.dart`, `org_institution_roadmap.dart`, `org_my_journey.dart` |
| Grades and Monitoring & Review | see section 3 | see section 3 |
| Exams | Exam Engine (`exam_engine/`), core `features/exams/` (policy, gates, identity, grade visibility, proctor policy), `org_exam_schedules` | `lib/features/exams/` (+ folder `CLAUDE.md`) |
| Exports / printables | `features/exports/` (Export Studio datasets with per-column visibility, schedules, links), `org_export_templates` (Export Hub), `features/org/services/org_doc_export.py` | `lib/design/export/`, `lib/design/export_hub/`, `org_reports/` |
| Help | `features/platform/help_service.py`, `data/help_seed.json`, `data/page_registry.json` | `HelpInfoButton(pageId:)`, `lib/features/help/` |
| Audit | `OrgAuditLog` (append-only by Postgres trigger; actor, role, action, entity, before / after, ip, user agent, request id); platform `admin_audit_log`; Data Lab `data_lab_audit`; engine `manual_changes` | `org_page` activity feed, `data_lab_history_sheet.dart`, `exam_grade_log_screen.dart` |
| Consent / privacy | `sensitive_consents`, `features/auth/privacy_export_service.py`, `features/platform/privacy_audit.py`, advising `retention.py`, `privacy.py` | `profile` privacy pages |

---

## 3. Monitoring & Review («الرصد والمراجعة») deep-dive

### 3.1 What exists (four cooperating parts, one marks store)

| Part | Where | Role |
|---|---|---|
| **Data Lab = the gradebook, the ONLY store of component marks** | B: `data/data_lab_models.py`, `features/datalab/data_lab_service.py`, `features/datalab/api/data_lab.py`; F: `lib/features/data_lab/` | Per course: `data_lab_columns` (kind builtin · custom · calculated, `max_value`, `formula`, `visible_to_students`, `is_locked`), `data_lab_rows` (one per student, `identifier` = seat / university number), `data_lab_cells`, `data_lab_imports`, `data_lab_audit` |
| **Mark sessions — «مراجعة الدرجات» by camera and mark import (D-241 – D-243, D-355)** | B: `exam_engine/routers/marks.py`, `services/mark_sessions.py`, `mark_templates.py`, `mark_sheets.py`, `gradebook_client.py`, models `MarkSession` / `MarkPage` / `MarkRow` / `OmrTemplate` / `ManualChange`; core side `features/exams/api/internal_gradebook.py`; F: `lib/features/exams/marks/` | A session compares (`review`) or fills (`import`) ONE Data Lab column from photographed papers of a registered template; the engine owns no marks and writes one cell only on a person's `decide(action="apply")` with `expect_old` |
| **Grade Cam — «رصد الدرجات» / «مراجعة الدرجات» on the phone (D-2340 – D-2343)** | F: `lib/features/exams/grade_cam/` (on-device ONNX reader, rules `grade_cam_rules.dart`, export); B: `features/exams/api/grade_cam_router.py`, `data/grade_cam_models.py` (migration 0232); docs `F:docs/grade-cam/` | Camera entry of exam-cover marks with arithmetic checks C1–C4; review mode compares with an uploaded Excel / CSV; output is an exported sheet + a synced session record (`grade_cam_sessions` JSON, no photos). **It does not write the gradebook.** |
| **Registrar final grade** | B: `org_registrations.percent / letter / grade_state` (`features/org/academic/registrar/service.py` `put_grades`, `submit_grades`, `approve_grades`), interim mark `interim_percent`; F: `org_registrar_member.dart`, `org_registrar_midterm.dart` | The permanent transcript row per student × course × term; the only place GPA and standing read |

### 3.2 Data model, roles, statuses, locking, audit, import / export

| Aspect | Today |
|---|---|
| Sheet unit | one Data Lab **column** of one **course** (a course is planned for one term through `OrgCourse.term_id` / `OrgCourseRun`); component = a custom number column; total = a calculated column |
| Who may enter | `data_lab_service.teacher_course`: the course's teacher, a platform admin, or org staff holding `data_lab` view / update on the course's department; assistants via `CourseStaffGrant`. No per-sheet list of entrants or reviewers |
| Entry steps | manual cell edit (`PUT …/cells`), Excel import (preview → commit), exam results pushed into a builtin column (`results_datalab.py`), mark-session `import`, Grade Cam `entry` → export → import |
| Review steps | mark-session `review` (rows land in lists match · mismatch · unreadable; a person decides each: apply / keep / fix), Grade Cam `review` (outcomes clean · needs_look · arith_error · mismatch · not_in_sheet · duplicate). **One round**; no second independent reviewer, no discrepancy record between two reviewers |
| Statuses | column `is_locked` (bool); mark session `open` / `closed`; mark page `queued` / `read` / `rejected` / `failed`; registrar `grade_state` none → draft → submitted → approved (approved = locked, registration `completed`) |
| Locking / reopen | Data Lab: `is_locked` blocks edit and import (409 `column_locked`) and is toggled by anyone with update rights; registrar: `approved` is final in `put_grades` (no reopen route) |
| Audit | `data_lab_audit` (who, row, column, old → new, note) on every write incl. the engine's (`note` carries the session); engine `manual_changes` (entity `mark_row`); `OrgAuditLog` for registrar approval; Grade Cam session `audit` JSON |
| Anonymity | none: every sheet shows names and identifiers |
| Events | none emitted for marks (only the SSE / FCM events of exams) |
| Import / export | Data Lab import (xlsx preview / commit, merge key) and export (`POST …/export`, Export Studio dataset); Grade Cam xlsx in the sheet's own shape; mark-session corrected `sheet.xlsx` |
| Permissions module | `data_lab` (view · update · export, department-scoped); kill switches `exam.grade_cam` (+ per-user access list `feature_access_*`), Data Lab settings per course |
| Tests | B: `tests/exam_engine/e2e_mark_sessions.py`, `e2e_mark_templates.py`, `e2e_mark_table.py`, `mark_rules_fx_unit.py`, `tests/org_v2/e2e_grade_cam.py`, `e2e_registrar.py`, `tests/marksheet/`; F: `test/exams/` |

### 3.3 Contract of B6 §8 → existing capability → gap → how it is closed

Every extension is **additive and inactive for a column no Control has claimed**: the hook is one lookup
`control_claim(column_id)`; no claim → the existing code path runs untouched, so the existing tests pass unchanged.

| # | Contract item | Existing capability | Gap | Closing extension (Phase 7) |
|---|---|---|---|---|
| 1 | Sheet per course offering and component, max and scale from the Bylaw | Data Lab column per course, `max_value` | no link to term / offering / component kind; max not read from rules | new `govorg_ctl_sheets` (control_id, course_id, term_id, `data_lab_column_id` UNIQUE, component, max from `settings.registrar`); the column stays the owner of the marks |
| 2 | Blind roster by secret number until `vault_opened` | rows carry name + identifier | no secret numbers, no masking | new `govorg_ctl_secret_numbers` (sheet, row → number, encrypted map); a **masked read** in `data_lab_service.build_grid` and `internal_gradebook.values` when the sheet is claimed and the vault is closed (name / identifier replaced by the secret number) |
| 3 | Entrants and round-1 / round-2 reviewers per sheet; CTL-R14, CTL-R15 | course teacher / `data_lab` right | no per-sheet assignment, no "distinct persons" rule | new `govorg_ctl_assignments` (sheet, person, role entrant · reviewer_1 · reviewer_2); guard added to `teacher_course()` / `set_cell()` / `MarkSession` create for claimed sheets only |
| 4 | Entry and review windows per sheet | `is_locked` only | no windows | `entry_opens_at / closes_at`, `review_opens_at / closes_at` on `govorg_ctl_sheets`; write guard |
| 5 | StudentExamStatus flags; flagged cells take no mark | registrar `denied`, lifecycle status | not visible to the gradebook | new `govorg_ctl_student_status` (sheet, row, status); `set_cell` refuses a flagged cell (422 `cell_flagged`) |
| 6 | Cover total compared with the sum of question marks | Grade Cam C1–C4 (device), mark sessions `paper_sum_error` (server) | result not stored on the sheet | the session's check result written to `govorg_ctl_sheet_events`; no new arithmetic |
| 7 | Events to Control (`entry_started` … `sheet_reopened`) | none | all | `govorg_ctl_sheet_events` written from the guards above and from mark-session close; emitted on `LiveEvents` + the outbox for the engine side |
| 8 | Read reconciled marks with provenance | `data_lab_cells` + `data_lab_audit` | no "reconciled" notion with two rounds | round entries stored in new `govorg_ctl_round_entries` (sheet, row, round, value, by); the reconciled value is what `set_cell` finally writes; read API joins cells + audit |
| 9 | Adjustment layers (mercy, grievance) above raw marks | none (a change overwrites the cell) | all | new `govorg_ctl_adjustments` (sheet, row, type, delta, decision ref, author); raw cell untouched; the result book reads raw + layers |
| 10 | Reopen only through CTL-R20 | `is_locked` toggle by any updater | too permissive for a claimed sheet | for claimed sheets the unlock route answers 409 `control_locked` unless called by the Control's reopen action |

Ownership stays as the spec writes it: the existing service owns entry, review, discrepancies and marks; the Control
owns scope, grid, custody, anonymity, pipeline, mercy rules, book, approvals, hand-off and grievances. The lamps «رصد» /
«مراجعة» read `govorg_ctl_sheet_events`. The ResultSet handed to IT writes the registrar's existing
`org_registrations.percent / letter / grade_state` through the existing `put_grades` / `approve_grades` — no second
transcript. `field_training` grades arrive as a Data Lab import into a component column.

Two facts the Control chapter must respect: (1) Grade Cam reads on the phone and never writes the gradebook, so on a
claimed sheet its «رصد» output enters as a round entry through a new import step, not directly; (2) the engine's
`mark_sessions` live in schema `exam` and reach the gradebook only through `/internal/v1/courses/{cid}/gradebook/…`,
so the claim guard belongs on the core side of that seam (`internal_gradebook.py`), never in the engine.

---

## 4. UI inventory (UX-R1: existing or new)

| Part C component | Status | Existing implementation (F:lib/…) | Note |
|---|---|---|---|
| Layout shell, navigation | existing | `design/app_shell.dart` (`AppShell`, `DashboardItem`, `LazyTabStack`, `RailShell`, `MobileShell`), `features/org/workspace/ws_shell.dart` | the «الكلية» area is one new `DashboardItem` / org section |
| Page header (identity · search · bell · help · profile) | existing | `features/org/org_page_header.dart` (`OrgPageHeader`, `OrgPushedPage`), `design/app_page_header.dart` | |
| Breadcrumb «مسار التنقل» | existing (partial) | breadcrumb in `design/app_page_header.dart`, `master_detail/entity_detail_page.dart` | reused; RTL already handled |
| Unit rail (eight fixed tabs) | existing base | `design/app_side_tabs.dart` (`AppSideTabs`, `AppSideTabsFrame`) | new thin wrapper `GoUnitRail` fixing order / labels |
| Hub / tile «مربع» | existing | `design/app_tiles.dart` (`AppTile`, `AppIconBox`), `design/app_more_grid.dart` (`AppMoreGrid`, `AppMoreSection` = bands) | tile anatomy matches UX-R16; column counts follow `Breakpoints` |
| The one table | existing | `design/app_data_table.dart` (`AppDataTable`), `master_detail/entity_list_page.dart` (`EntityListPage`: search, filters, saved views via `saved_views`, bulk bar, export), `design/app_pagination.dart`, `app_hscroll.dart` | stacked cards on phones already the org rule |
| The one form | existing | `design/app_kit.dart` (`AppField`), `app_inputs.dart`, `app_number_field.dart`, `AppDropdown`, `features/org/org_dynamic_form.dart` (schema-driven form) | new: three-box date field, top error summary, autosave indicator |
| Wizard (Flow) | existing pattern, new kit | `features/org/org_institution_wizard.dart` (`WizardStepStrip`, `WizardNavBar`), `org_timetable_wizard.dart`, `onboarding/onboarding_wizard.dart` | new generic `GoFlow` (vertical step list, review step, confirmation, «بطاقة الخطوات»), built from these parts |
| Record side panel | existing | `design/master_detail/` (`MasterDetailScaffold`, `EntityPanel`, `EntityDetailView`, `EntityDetailPage`), `design/app_side_sheet.dart` | panel enters from the end side; Esc closes (`AppKeyboardSupport`) |
| Status chip | existing | `design/app_chips.dart`, `app_badges.dart` | new: the six-category map (one table, colours from `context.colors`) |
| Timeline «المسار» | existing | `master_detail/entity_timeline.dart`, `governance/gov_ui.dart` (`GovTimeline`), `design/app_roadmap.dart` (`AppStatusPath`) | |
| People-picker | existing parts | `governance/gov_request_parts.dart` (member picker, `GET …/public/governance/{org}/people`), `workspace/ws_people.dart`, `design/edu_pickers.dart` | new generic `GoPeoplePicker` (tray, paste-a-list) |
| Empty / loading / error / no permission | existing | `design/app_states.dart` (`AppEmpty`, `AppLoadingState`, `AppErrorState`, `AppNeedsConnection`, `AppStateView`), `AppListSkeleton` | |
| Dialogs, sheets, toasts, confirm, undo | existing | `showAppSheet`, `appConfirm`, `design/app_notice.dart` (`showAppNotice`), `app_overlays.dart` | undo-toast with a 10 s action: check `showAppNotice` action support in Phase 1, extend if absent |
| Global search | existing | `features/org/org_command_palette.dart` (Ctrl+K, `org_search.py`), `master_detail/entity_search_palette.dart` | new result groups (requests, services) |
| Notifications bell + panel | existing | `NotificationIcon`, `AttentionBadge`, `lib/features/messaging/inbox/unified_inbox.dart`, `needs_my_action_page.dart` | «مطلوب مني» = the action inbox |
| Help «؟» | existing | `HelpInfoButton(pageId:)` → `GET /help/pages/{id}` | every new page gets a `gov.*` help id |
| Charts | existing | `design/app_charts.dart` (no chart package, D-063), `app_kpi.dart` | |
| Print template | existing engines, new template | Export Studio / Export Hub writers, `package:pdf`, font `uiNotoNaskh` | new `GoPrintSheet` (A4, letterhead, signature blocks, footer serial + QR) |
| Bookshelf / library | existing | `features/home/student/library_cabinet_page.dart`, `design/stu_home_tokens.dart` | metaphor reuse only; not the Library unit (D1.3) |
| Roadmap | existing | `design/app_roadmap.dart` (`AppRoadmap`, `AppRoadmapNode`) | |
| "Statistics book" | existing | `design/book/book_flip_view.dart` (`BookFlipView`, respects Reduce motion) | plain fallback = the table (UX-R47) |
| Colour / typography tokens | existing | `design/app_tokens.dart`, `context.colors` (server theme; NextBrain petrol + orange), `appText(...)`, `AppFonts.family` | spec's `[DEFAULT]` colours do not apply; **no new palette** (owner rule) |
| Dark mode | existing | theme provider | offered, as the host has one |
| Icon set | existing | Material icons + `design/kit_line_icons.dart`, `DirIcons` for mirrored ones | |
| Keyboard | existing | `AppKeyboardSupport`, `EnterSubmits` | |
| Layout test harness | existing | `test/ui/layout_harness.dart` (`expectNoLayoutErrors`: 320×640 and 1400×900, ar / en, text ×1.3) | add 1366×768 for staff pages |

---

## 5. Concept mapping

Verdict: **reuse** = used as is · **extend** = additive columns / settings on the existing owner · **new** = new table
(prefix `govorg_`) or new code. Existing names stay in code; the spec name is the API / UI vocabulary of the gov layer.

### 5.1 Section 0.4 concepts

| Spec concept | Verdict | Existing owner | What is added |
|---|---|---|---|
| Organization «المؤسسة / الكلية» | extend | `organizations` (`type`, `parent_id` already give University → Faculty) | `settings.gov_org` JSON: enabled flag, kind, university name, academic-year start, default head title, council numbering policy, setup status (`draft` / `in_setup` / `active` / `archived`) — the row's own `status` (platform review) is untouched |
| Unit «وحدة تنظيمية» | extend | `org_departments` | nullable columns: `unit_kind` is NOT added — the existing `kind` keeps its values and gains `special_unit`, `committee`, `control` (all ≤ 16 chars); `template_keys` JSON, `lane_position_id`, `head_title_label`, `unit_status`, `restricted`, `control_binding` JSON. Mapping: `scientific` = academic department, `service` = service department |
| Unit Template «قالب وحدة» | extend | `institutions.TEMPLATES` (17) | new data catalog `data/govorg_seed/unit_templates.json` with the A1 keys (≈ 70), versioned; alias map from the legacy keys (5.3) |
| Position «منصب» | new | today: `OrgDeptMember.is_head / acting`, system roles `dean`, `vice_dean_*` | `govorg_positions`, `govorg_position_assignments`; holding a position **writes the existing** `OrgRoleAssignment` (dated) / `OrgDeptMember.is_head`, so permission resolution stays `org_ctx` |
| Delegation «تفويض» | extend | `org_work_delegations` (global · scoped, dated, revocable, per department) | nullable columns: `position_assignment_id`, `bundles`, `status`, `reason`, `decision_no`, `file_ref`, org-wide scope flag; mandatory end enforced for gov-org organizations only |
| Service «خدمة» | extend | `org_work_categories` + department `features` | a service = a published request type shown as a card; no second table |
| Request «طلب» | extend | `org_work_items` | see 5.2 Request |
| Referral «إحالة» | extend | `org_work_routes` (+ `forward` JSON, D-890) | nullable `purpose`, `instruction`, `reply`, referral status columns |
| Regulation & Guide «اللائحة والدليل» | new | nearest: `org_materials` (files), `org_term_items` (terms) | `govorg_regulation_pages` (+ versions); attachments reuse `org_materials` |
| Person 360 «الملف الشامل» | extend | student file (`features/org/students/file.py`, `student_file_page.dart`), `ws_person.dart`, advising student 360, `master_detail` detail view | `govorg_profile_sections` registry; existing files become registered sections; staff persons gain the same page |

### 5.2 Part A entities

| Entity (owner) | Verdict | Existing model | Notes |
|---|---|---|---|
| Organization (A1) | extend | `Organization` | see 5.1 |
| Unit Template (A1) | extend | `institutions.TEMPLATES` | data file + bundle loader |
| Unit (A1) | extend | `OrgDepartment` | see 5.1 |
| Position (A1) | new | — | `govorg_positions` |
| PositionAssignment (A1) | new | `OrgRoleAssignment` (`valid_from / valid_to`) is the permission effect | `govorg_position_assignments` (basis, decision no / date / issuer, file, absences) |
| UnitMembership (A1) | extend | `OrgDeptMember` (staff team) | nullable `starts_at`, `ends_at`, `status`; `OrgUnitMember` (people who *joined*) stays what it is |
| HandlerMatrix (A2, edited in A1) | new | today: any team member with the module right handles | `govorg_handler_matrix`, `govorg_substitutes`; the four ticks map onto `workflow` actions (5.4) |
| Delegation (A1) | extend | `OrgWorkDelegation` | see 5.1 |
| CouncilProfile (A1) | extend | `OrgCouncil` | nullable: `parent_council_id`, `temporary_until`, `frequency`, `seat_classes`, `notify_deadline_days`, `higher_body`; `level` gains values through data |
| CouncilMembership (A1) | extend | `OrgDeptMember` of the council entity (`vote_weight`) + `OrgCouncil.chair_user_id / secretary_user_id` | nullable `capacity`, `basis`, `rank`, `votes`, `term_start`, `term_end` |
| Session (A1) | extend | `OrgCouncilSession` (draft · published · voting · closed · cancelled) | nullable `number`, `academic_year`, `place`, `phase` (the spec's states); the existing `status` keeps its meaning. Mapping in 5.5 |
| AgendaItem (A1) | extend | `OrgCouncilAgendaItem` | nullable `source`, `presenting_dept_id`, `competence_ref`, `summary`, `restricted_to_ranks`, `phase` |
| CouncilDecision (A1) | new | today the decision is the agenda row (`status`, `decision_no`, `tally`) + `OrgWorkItem.decision` | `govorg_council_decisions` 1:1 with the agenda row (outcome, text, executing unit, due date, execution status); `decision_no` stays on the agenda row |
| AttendanceRecord (A1) | new | — (voting is asynchronous today) | `govorg_council_attendance` |
| Minutes (A1) | extend | `OrgCouncilSession.minutes` JSON + Export Hub placeholders | nullable signature / notification / ratifying-session columns |
| RequestType + FormField, RequiredDocument, EligibilityRule, FeeHook, BudgetHook, WorkflowStep, SubStatus, CouncilPath, SLAPolicy, OutputTemplate (A2) | extend | `OrgWorkCategory` (`key`, names, `kind`, `form_id`, `sla_hours`), `OrgForm.fields`, chains in `settings.governance.chains` | nullable `definition` JSON on the category holding the versioned schema (fields, documents, rules, hooks, steps, sub-statuses, council path, SLA, output templates), plus `type_status`, `type_version`, `sensitivity`, switches; published versions snapshotted in `govorg_request_type_versions` |
| Request (A2) | extend | `OrgWorkItem` | nullable: `engine` (`v1` default / `v2`), `number`, `type_version`, `origin`, `v2_status` (the fourteen), `sub_status`, `step_no`, `holder_kind`, `holder_dept_id`, `holder_user_id`, `holder_since`, `rating`, `parent_item_id`. The legacy `status` keeps being written as a projection (5.5), so every existing list, badge and test keeps reading it |
| TimelineEvent (A2) | extend | `OrgWorkEvent` (append-only, `internal` flag) | nullable `position_id`, `delegation_id`, `from_holder`, `to_holder` |
| Appeal (A2) | new | governance `resubmit` (new chain round) | `govorg_appeals` |
| Referral (A2) | extend | `OrgWorkRoute` | see 5.1 |
| CouncilMemo (A2) | new | route `action = vote` → agenda row | `govorg_council_memos` (drafted text, head approval) referencing the agenda row |
| ClearanceLine (A2) | new | — | `govorg_clearance_lines` |
| Substitute (A2) | new | — | `govorg_substitutes` |
| WalletDocument (A2) | new, fed by existing | `org_case_documents` (onboarding, verify / reject / waive / defer), `org_work_attachments` | `govorg_wallet_documents`; onboarding documents are linked in, not copied (storage ref shared) |
| OfficialDocument (A2) | new | precedent: `cert_issued` + public `GET …/verify/{token}` | `govorg_official_documents` + one public verification route; certificates keep their own table |
| Hold (A2) | new | nearest: `org_student_flags`, registrar blocks | `govorg_holds`; registrar `blockText` gains the hold check through the provider interface |
| Notification (A2) | reuse | `Notification`, FCM, SSE, e-mail, `attention_service` | new event keys in `live_update_service.py` and `AttentionTabs` |
| AuditLog (A2) | extend | `OrgAuditLog` (append-only trigger) | nullable `position_id`, `delegation_id`, `acting_ref`, `device`; no private log anywhere |
| AccessLog (A2) | new | today `student.file_viewed` rows in `OrgAuditLog` (`students/access_log.py`) | `govorg_access_log` (who, what, when, why); the student-file log keeps working and is read into the same view |
| Sensitivity level (A2) | new | RLS per org tree, `member_documents` right, `helpers.pii` encryption, Export Studio per-column `visible` | a three-value column on gov tables + one masking helper; `vault` ACL in `govorg_vault_acl` |
| ConsentRecord (A2) | extend | `sensitive_consents` | new consent kinds; nullable `given_by`, `method` |
| Anonymous intake (A2) | extend | `OrgWorkItem.is_anonymous`, complaint anonymity | follow-up code (hashed) column |
| Guest intake (A2) | new | precedents: onboarding intake link (`org.onboarding.intake`), `external_source` (D-891) | public router + rate limit (`auth_attempts`) |
| SecureLink (A2) | extend | `features/org/core/file_links.py`, `org_shares` | single-use + revocation columns or `govorg_secure_links` (decided in Phase 2 after reading `file_links.py` fully) |
| ProfileSection, People served (A2) | new | see Person 360 | registry + population rule per unit |
| RegulationPage (A2) | new | see 5.1 | |
| Correspondence, Circulation, ArchiveFile (A2) | new | nearest: `OrgAnnouncement` + recipients (circulation-like), `OrgMessage` | `govorg_correspondence`, `govorg_circulations`, `govorg_archive_files` |
| LegalCase (A2) | new | — | `govorg_legal_cases` (`vault`) |
| StandardSet, Standard, Indicator, EvidenceItem, EvidenceRule, CourseFile, Survey, AuditVisit, ImprovementAction (A2) | new | surveys: `OrgForm(kind=survey)` is reused for Survey | `govorg_qa_*` |
| DataSubjectRequest, BreachRecord, RetentionRule (A2) | new, beside existing | `privacy_export_service.py` (data export), advising `retention.py`, account deletion tick | `govorg_dsr`, `govorg_breaches`, `govorg_retention_rules` |

### 5.3 Unit-template keys: legacy → spec

`OrgDepartment.template_key` values written by Institutions stay as they are; the gov layer reads `template_keys`
(JSON), backfilled idempotently **only when an organization switches gov-org on**.

| Legacy key (`institutions.TEMPLATES`) | Spec key (A1 catalog) |
|---|---|
| `academic_department` | `academic_department` |
| `student_affairs` | `student_affairs` |
| `exam_control` (preset `course_control`) | `control` (one unit becomes the first Control; `examinations` is a new unit) |
| `youth_care` | `youth_welfare` |
| `staff_affairs` | `staff_affairs` (+ new `faculty_affairs`) |
| `academic_advising` | `academic_advising` |
| `postgraduate` | `postgraduate_studies` |
| `medical_unit` | `medical_clinic` |
| `library` | `library` |
| `quality` | `quality_assurance` |
| `it` | `it_unit` |
| `graduates` | `alumni` (or `graduates_affairs`; see Q-05) |
| `international_relations` | `cultural_relations` |
| `training` | `field_training` (or `training_unit`; see Q-05) |
| `admissions_registration` | merged into `student_affairs` (`template_keys` = both) |
| `scholarships_aid` | hosted by `youth_welfare` (Social Solidarity Fund) |
| `community_service` | `community_service` |
| presets only: `finance`, `hr`, `exams`, `complaints_office`, `student_control`, `subject_control` | `financial_affairs`, `staff_affairs`, `examinations`, `custom_unit`, `control`, `control` |
| councils (kind `council`, level faculty / department) | `faculty_council`, `department_council` |

### 5.4 Roles and capabilities

| Spec | Existing |
|---|---|
| Org Admin / founding admin | `OrgMember.role = org_admin` |
| Dean, three Vice Deans | system roles `dean`, `vice_dean_education_students`, `vice_dean_postgraduate_research`, `vice_dean_community_service` (D-964) |
| Faculty Secretary «أمين الكلية» | **missing** system role → new `faculty_secretary` (additive entry in `SYSTEM_ROLES`; `ensure_system_roles` backfills) |
| Unit Head / member | `dept_head`, `dept_staff` + `OrgDeptMember.is_head` |
| Council secretary | `council_secretary` |
| Auditor | `viewer` (read only) |
| DPO | **missing** → new system role `dpo` |
| `requests.handle` / `.decide` / `.refer` | `workflow` `update` / `approve` / `update` (route) — the matrix narrows per request type |
| `documents.sign` | new action on a new module `official_documents` (additive module in `MODULES`) |

### 5.5 Status projections (legacy columns keep their meaning)

| Spec request status | Legacy `org_work_items.status` written beside it |
|---|---|
| `draft` | `draft` |
| `awaiting_payment`, `submitted` | `open` |
| `under_review`, `returned_to_applicant`, `reopened`, `referred`, `with_external_body` | `in_review` |
| `awaiting_council` | `in_council` |
| `approved`, `completed` | `approved` (then `closed` on completion) |
| `rejected` | `rejected` |
| `cancelled` | `withdrawn` |
| `expired` | `closed` |

| Spec session state | Legacy `org_council_sessions.status` |
|---|---|
| `draft`, `postponed` | `draft` |
| `agenda_approved` | `published` |
| `in_session` | `voting` |
| `minutes_draft`, `minutes_signed`, `closed` | `closed` |
| `cancelled` | `cancelled` |

### 5.6 Part B entities that D1.2.7 says already exist (for Phases 5–8)

| Spec entity | Existing owner |
|---|---|
| Bylaw | `Organization.settings["registrar"]` over `policy.DEFAULT_RULES` + `study_system` / `OrgProgram.system_type` |
| Term | `OrgTerm` |
| CourseOffering | `OrgCourse` (`term_id`, `offered_terms`, `expected_enrollment`) + `OrgCourseRun` |
| Section | `OrgSection` |
| TeachingAssignment | `OrgCourse.eligible_staff`, `OrgCourseLoad`, `OrgSection.instructor_id`, timetable slots |
| Registration, AcademicRecord | `OrgRegistration` |
| AdvisingAssignment | `adv_assignments` (+ `adv_assign_runs` for automatic distribution) |
| StudentFile, EnrollmentRecord, StatusDecision | onboarding case + `OrgStudentAcademic` + `org_student_status_events` |
| Space, TimetableVersion | `OrgRoom`, `OrgSchedule` + `OrgScheduleRevision` |
| ExamTimetable | `OrgExamSchedule`, `OrgExamSlot` |
| AccommodationProfile | `adv_accommodations` |
| mark | Data Lab cell (section 3) |

---

## 6. Risks and conflicts, with resolutions

| # | Risk / conflict | Resolution |
|---|---|---|
| R1 | **Part A duplicates Governance + Institutions.** Building new Organization / Unit / Request / Council tables would break rule 0.3.2 and split data used by student lifecycle, advising requests, the action inbox and badges | Extend the existing tables (section 5). New tables only for concepts with no owner. Not blocking |
| R2 | **Fourteen request statuses vs the ten legacy ones**, read by many screens and tests | `engine` column: `v1` items behave exactly as today; `v2` items carry `v2_status` and keep writing the legacy `status` as a projection (5.5). Gov-org organizations create `v2` items; nobody else does |
| R3 | **`org_departments.kind` is `VARCHAR(16)`**; `academic_department` and `service_department` do not fit and a column may not be retyped | keep `scientific` / `service` in storage and map names at the API edge; add only the short kinds `special_unit`, `committee`, `control` |
| R4 | **Template keys differ** from the A1 catalog, and D1.5 says keys are exactly A1's | alias map + `template_keys` JSON (5.3); legacy `template_key` never rewritten |
| R5 | **Feature flags here can only hide** (default visible); the spec needs default OFF per organization | per-organization opt-in `settings.gov_org.enabled` (false when absent) checked by one server dependency `gov_org_ctx` on every new route (403 `gov_org_off`) and by one app gate; plus the catalog kill switch `org.gov_org` (and children) so a super admin can hide it everywhere. Q-01 |
| R6 | **Existing councils vote asynchronously online; the spec describes a sitting session** with attendance and recorded counts | both modes on one model: a council keeps its `meeting_mode`; the spec's states live in `phase`; attendance is a new table; recorded counts write the same tally columns. Existing weighted votes and conflict-of-interest stay |
| R7 | **`vault` data must be invisible to Org Admins**, but `org_ctx` gives an org admin every right and RLS isolates per organization tree, not per record | vault tables never go through generic module rights: their service functions check `govorg_vault_acl` only, list / search / export / notification code never selects them, and a test proves an org admin gets 404. No existing permission changes meaning |
| R8 | **Two i18n mechanisms**; org screens use inline `t(ar, en)`, the spec wants keys and a "key exists in Arabic" check | gov-org strings are keys in `assets/translation.json` under `gov.*` (Part C's numbered strings as `gov.s.<n>`), both languages; a test checks every `gov.*` key used exists with an Arabic value. Q-03 |
| R9 | **Arabic register**: NextBrain's product voice is «فصحى لبقة»; the spec demands Egyptian formal administrative Arabic and exact terms | the spec's terms are used verbatim inside the «الكلية» area only; existing screens keep their texts |
| R10 | **Org PUTs replace whole objects**; additive fields could be wiped by an older client | new fields are written only by new gov routes; existing PUT handlers are changed to preserve unknown gov fields (tested) |
| R11 | **Marks**: the spec assumes a two-round server-side review service; the existing one is a gradebook + one-round camera review + on-device entry | section 3.3: additive tables keyed by the Data Lab column, guards active only for claimed columns |
| R12 | **Exam Engine is a separate service and schema**; the core may not import it | Control hooks live in the core (`internal_gradebook.py`, `data_lab_service.py`); events to the engine go through the outbox |
| R13 | **Person key = national ID**; users are keyed by `users.id`, and the national ID is optional identity data | `user_identity_values(national_id)` is the lookup key for search and matching; the primary key stays `users.id`; persons without an account (external applicants) get an onboarding-style shell record. Q-07 |
| R14 | **Money**: the platform has payments (Moyasar / Paymob / manual transfer) for subscriptions, not for faculty fees | the request engine only waits for paid / exempt signals (as the spec says); Phase 8 decides whether `financial_affairs` records payments by hand or reuses a provider. Q-09 |
| R15 | **Scale**: ≈ 70 unit templates, 16 journeys, hundreds of rule IDs on a Flutter app with strict layout tests | bundles are data files loaded by one loader; screens are six templates only; each phase ships its own tests and nothing is "seeded for later" in a real organization |
| R16 | **Test cost on this machine** (two heavy Flutter runs at a time, `hubs_lock.sh`) | per-phase: only the tests around the change; full suites once per merge by the lead (owner rule) |
| R17 | **Demo organization**: `scripts/dev/seed.py` already seeds a demo faculty with governance data | a new `seed_gov_org` step adds a second, separate demo organization so existing seed checks (`check_seed.py`) are untouched |
| R18 | **Alfaheem** is a separate product copy | nothing here touches it; sync is the lead's step after NextBrain is pushed |
| R19 | **Help and feature guide rules**: every user-facing feature must be in `data/app_features_guide.json`, every page id in help, every kill switch in the catalog | each phase adds its rows and regenerates `docs/api_paths.json` / `docs/feature_keys.json` (contract tests fail otherwise) |
| R20 | **Browser E2E** has no project framework | section 1.5 |

**Blocking conflicts: none.** Nothing in the spec requires destroying or rewriting an existing feature.

---

## 7. Implementation plan (Part E adapted)

Conventions for every phase:
- Back package `B:features/org/govorg/` (`api/` routers + services), models `B:data/govorg_models.py` (+ `govorg_<area>_models.py` per later phase), tables `govorg_*`, revisions from `0237`, seeds `B:data/govorg_seed/*.json`, tests `B:tests/org_v2/e2e_govorg_*.py` and `govorg_*_unit.py`.
- Routes: staff `/api/v1/org/orgs/{org_id}/govorg/…`, members `/api/v1/org/public/{org_id}/govorg/…`, signed-out `/api/v1/public/govorg/…`; every route depends on `gov_org_ctx`.
- Front folder `F:lib/features/org/govorg/` (files `go_*`), design blocks `F:lib/design/gov/`, tests `F:test/org/govorg_*_test.dart` and `F:test/ui/govorg_*_layout_test.dart`.
- Always touched: `B:features/platform/feature_catalog.py`, `B:data/app_features_guide.json`, `B:data/help_seed.json`, `B:FLUTTER_API_CHANGES.md`, `B:docs/DECISIONS.md` / `F:docs/DECISIONS.md` (new D-numbers), contract snapshots, `F:assets/translation.json`, `docs/gov-org/PROGRESS.md`, `TRACEABILITY.md`.

| Phase | Extends | Back files (add / change) | Front files (add / change) |
|---|---|---|---|
| **1 Structure** | `Organization.settings`, `OrgDepartment`, `institutions.py`, `OrgDeptMember`, `OrgCouncil`, `OrgAuditLog`, `org_catalog.py` | add `govorg/flag.py` (`gov_org_ctx`), `catalog.py` (bundle loader, alias map), `units.py`, `positions.py`, `handler_matrix.py`, `permissions.py`, `confirm_register.py`, `settings_store.py` (`[LAW]` / `[DEFAULT]` settings with `source_confidence`), `api/govorg_structure_router.py`; `data/govorg_models.py`; revision 0237 (+ nullable columns); change `org_catalog.py` (roles `faculty_secretary`, `dpo`; module `official_documents`), `main.py` (router), `scripts/dev/seed.py` (`seed_gov_org`) | add `go_api.dart`, `go_models.dart`, `go_strings` keys, `go_gate.dart`, `go_role_home.dart`, `go_org_hub.dart`, `go_admin_hub.dart`, `go_setup_wizard.dart`, `go_unit_shell.dart` (rail + eight tabs with designed empty states), `go_structure_page.dart`, `go_catalog_page.dart`, `go_positions_page.dart`, `go_matrix_page.dart`, `go_confirm_register.dart`, `go_wiring.dart`; `lib/design/gov/` (`go_flow.dart`, `go_unit_rail.dart`, `go_status_chip.dart`, `go_people_picker.dart`, `go_date_boxes.dart`); change `org_dashboard_model.dart` / `ws_shell.dart` (one entry), `org_member_dashboard.dart` (one tile), `AppNavigator` (deep links), `org_command_palette` (groups) |
| **2 Request engine** | `OrgWorkCategory`, `OrgWorkItem`, `OrgWorkRoute`, `OrgWorkEvent`, `governance/items.py` · `routing.py` · `chain.py` · `escalation.py` · `attachments.py` · `notify.py`, `sensitive_consents` | add `govorg/request_types.py`, `requests.py` (state machine, pure transition table), `referrals.py`, `sla.py`, `holds.py`, `wallet.py`, `official_docs.py`, `verify_public.py`, `people_served.py`, `regulation.py`, `person360.py`, `sensitivity.py`, `access_log.py`, `intake_public.py`, `secure_links.py`, `providers.py` (D1.6 interfaces), routers; revisions; tick in `scheduler_service.py` (SLA, expiry, idle drafts) | add `go_request_builder.dart`, `go_apply_flow.dart`, `go_my_requests.dart`, `go_inbox_page.dart`, `go_request_record.dart`, `go_refer_dialog.dart`, `go_services_tab.dart`, `go_people_served.dart`, `go_regulation_page.dart`, `go_person360.dart`, `go_wallet.dart`, `go_verify_page.dart` (public route in `main.dart`), `go_print_sheet.dart` |
| **3 Delegation, absence, councils** | `OrgWorkDelegation`, `OrgCouncilSession`, `OrgCouncilAgendaItem`, `councils.py`, `council_meetings.py`, `forwarding.py` | add `govorg/delegations.py`, `acting.py`, `council_sessions.py`, `attendance.py`, `decisions.py`, `minutes.py`, `council_memos.py`, `external_referrals.py`, `correspondence.py`, `archive.py`; revisions | add `go_delegations_page.dart`, `go_council_home.dart`, `go_session_page.dart`, `go_agenda.dart`, `go_minutes_print.dart`, `go_memo_editor.dart`, `go_correspondence.dart`, `go_archive.dart` |
| **4 Student Affairs** | onboarding (`org_onboarding_cases`, documents, import), `features/org/students/` (status, file, requests, rules engine), `OrgStudentAcademic` | add `govorg/student_affairs/` (admission journey, verification queue, desk, rollover, military follow-up, discipline); bundle `student_affairs.json` | add `go_sa_*.dart`; change `students_wiring.dart` |
| **5 Departments, registration, advising, IT custody** | registrar (`policy.py`, `service.py`), `OrgSection`, `OrgRegistration`, `adv_assignments`, `OrgProgram`, `OrgCourse` | add `govorg/academic/` (department workspace, bylaw profile editor over `settings.registrar`, offering and demand, two-door registration, advisor distribution over `assign_algo.py`, custody records, `ResultSet` hand-over) | add `go_dept_*.dart`, `go_reg_*.dart`, `go_custody_*.dart`; change `org_registrar_member.dart`, `adv_wiring.dart` (advisor approval step) |
| **6 Spaces, maintenance, planning** | `OrgRoom`, `OrgRoomMember`, `OrgSchedule*`, `schedule_*` services, `OrgCourseLoad` | add `govorg/spaces/` (space register, booking, tickets with QR guest intake, teaching-load table, time profiles on top of the solver, plan road) | add `go_space_*.dart`, `go_booking_*.dart`, `go_ticket_*.dart`, `go_load_table.dart` |
| **7 Controls and examinations** | Data Lab (`data_lab_service.py`, `api/data_lab.py`), `internal_gradebook.py`, mark sessions (through the seam), Grade Cam import, `OrgExamSchedule`, proctor policy | add `govorg/control/` (scope, work grid, envelopes, secret numbers, pipeline board, mercy overlay, result book, approvals, hand-off, grievances) + `govorg_ctl_*` tables of 3.3; `govorg/exams/` (timetable, halls, seats, rota, checklist, cheating reports); small guarded hooks in `data_lab_service.py` and `internal_gradebook.py` | add `go_ctl_*.dart`, `go_exam_*.dart`; change `data_lab_screen.dart` (masked roster, window banner for claimed sheets only) |
| **8 Staff affairs, finance** | `OrgMember` (`academic_rank`), onboarding staff types, `features/billing/` (reference only) | add `govorg/hr/`, `govorg/finance/`; pay profile table (`restricted`) | add `go_hr_*.dart`, `go_fin_*.dart` |
| **9 Procurement, warehouses** | — | add `govorg/procurement/`, `govorg/warehouse/` (stock ledger, assets with QR, custody) | add `go_prw_*.dart` |
| **10 Postgraduate, research, cultural relations, library** | registrar (postgraduate bylaw), councils (path memos) | add `govorg/pg/`, `govorg/research/`, `govorg/library/` | add `go_pg_*.dart`, `go_lib_*.dart` |
| **11 Student life, medical, alumni, community, green, crisis, protected support** | `adv_accommodations`, `OrgAnnouncement` | add `govorg/student_life/`, `govorg/clinic/`, `govorg/alumni/`, `govorg/crisis/`, `govorg/support/` (`vault`) | add `go_slc_*.dart` |
| **12 Quality, legal, data protection, leadership views** | `OrgForm(kind=survey)`, `governance/faculty.py` (dean overview), `org_insights.py`, privacy export | add `govorg/quality/`, `govorg/legal/`, `govorg/dpo/`, `govorg/leadership.py` (bottleneck map) | add `go_qa_*.dart`, `go_legal_*.dart`, `go_dpo_*.dart`; role-home zones gain leadership content |
| **13 Hardening** | everything | full journey suite, authorization matrix, D5 performance checks, admin guide | `integration_test/govorg_journeys_test.dart`, RTL / a11y audit against Part C, Arabic proofreading, `TRACEABILITY.md` final |

Stubs (D1.6 provider interfaces) start in Phase 2 in `govorg/providers.py`; the table of stubs is kept in `PROGRESS.md`.
