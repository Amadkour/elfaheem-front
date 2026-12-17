# Gov-org Phase 10 — notes (B7: postgraduate, research, cultural relations, library)

Branch `feature/gov-org-p10` in both repositories (worktrees `_wt/gov-p10`), cut from `feature/gov-org` after
Phase 6. Written for the integrator; PROGRESS.md and OPEN_QUESTIONS.md are untouched on purpose.

## Done

| Step | What | Where |
|---|---|---|
| 10.1 | Ten `govorg_*` tables (no owner exists: the NextBrain course library is not the Library unit, D1.3); RLS | back `data/govorg_pg_models.py`, `migrations/versions/0247_govorg_postgrad.py` (revision `0247`, down `0243`) |
| 10.2 | Pure rules: legal clock, risk, shift, committee (PGR-R9), similarity, rewards (bands, shares, windows), mobility, loans | back `features/org/govorg/postgrad/rules.py` |
| 10.3 | Service + router `/govorg/pg` (journey, seats, radar, research, mobility, library, tick) | back `features/org/govorg/postgrad/service.py`, `api/govorg_postgrad_router.py`, `main.py` |
| 10.4 | Bundle: 15 request types, guide text, 15 `b7.*` settings, register rows B7-12-1 … 8 | back `data/govorg_seed/postgrad.json`; `rtypes.UNIT_BUNDLES`, `catalog.SETTINGS_BUNDLES` |
| 10.5 | Library ClearanceLine provider (E2E-12) | back `engine.LINE_PROVIDERS` + `(status, note)` answers (small engine seam, below) |
| 10.6 | e2e: every PGR-AC1–AC17, E2E-10, E2E-11, E2E-12 (library line), flag off, authorization | back `tests/org_v2/e2e_govorg_postgrad.py` — 314 checks green (SQLite) |
| 10.7 | Front: API, models, pages (sector home + radar, students table + bulk memos, student file with road / checklist / clock / committees, seats, claims + calculator + money trail, mobility board, library desk), unit and home cards, `gov.pg_*` strings (one block of 187 keys) | front `lib/features/org/govorg/go_pg_*.dart`, `go_unit_page.dart`, `go_home_page.dart`, `assets/translation.json` |
| 10.8 | Front tests (readers, keys, layout harness) | front `test/org/govorg_phase10_test.dart` |
| 10.9 | `FLUTTER_API_CHANGES.md`, `test/contract/api_paths.json` regenerated | |

Tests run: `e2e_govorg_postgrad` (314), and the neighbours touched by the seams: `e2e_govorg_requests` (257),
`e2e_govorg_structure` (263), `e2e_govorg_students` (271) — all green. Alembic on SQLite: upgrade head → downgrade
0243 → upgrade head, all exit 0. No Postgres run (integrator).

## Decisions (D-2660 – D-2679, back numbers; the integrator copies them into back `docs/DECISIONS.md`)

- **D-2660** B7 entities get `govorg_*` tables (no existing owner); Milestones, ClockEvents, ProgressReports and
  SimilarityChecks are JSON on the PGEnrollment row (always read with it).
- **D-2661** A PGRuleProfile is versioned per degree; an edit makes a new version, students keep theirs until
  `migrate` (PGR-R30, AC16); the answer shows how many students are on older versions (the impact preview).
- **D-2662** The legal steps of PGR-R1 / R2 / R3 / R11 / R28 take the decision *reference* of each level on the
  step itself (`decision_missing` names the rule and the missing levels). Council memos are drafted as requests
  (`enrollment_extension`, `pg_enrollment_cancel`, `degree_award`, drafted `on_behalf_of` the student) and travel
  through the Phase 3 memo/agenda path from there; the enrollment does not wait on the CouncilDecision rows.
- **D-2663** A semester is 6 months for the clock; "at risk" = in the last `b7.risk_semesters_left` (1) semesters
  of the maximum, or the maximum inside the radar (90 days).
- **D-2664** A suspension shifts every later milestone that is not done, waived or overridden (AC2); an extension
  moves only `max_duration`; `migrate` recomputes from scratch (suspended days applied to every report date).
- **D-2665** Main supervisor ranks: professor, associate_professor, assistant_professor (Egyptian «أستاذ مساعد»);
  caps are the setting `b7.seat_caps` (`rank:n` strings).
- **D-2666** PGR-R9 voting: supervisors share one vote; three votes; master's needs a member from outside the
  faculty (`external` faculty | university), PhD from outside the university. The kinship declaration is a
  required boolean on the proposal. The chair is the most senior by rank order.
- **D-2667** AC5: an expired committee is marked `expired`, the enrollment returns to `ready_for_defense`, both
  committed, then 409 `committee_expired` {renewal_offered}. A new committee is proposed the normal way.
- **D-2668** AC17: the entitlement lines (equal supervision shares, one line per examiner) are produced when the
  outcome is recorded; `ENTITLEMENT_SINKS` (Phase 8) takes them, else they stay on the committee and the Financial
  Affairs head is told.
- **D-2669** Reward amounts are hidden from the research officer who verifies (B7 §3 lists only claimant,
  co-authors' own share, the unit head, the Vice Dean and Financial Affairs).
- **D-2670** "One reward per Publication, ever": any non-rejected claim blocks a new one (AC11).
- **D-2671** Payment request (PGR-R25): `FUNDS_PROVIDERS` (Phase 8) answers availability; the fallback (D1.6 b) is
  a Financial Affairs member answering `funds` / `recheck` {available, reason} by hand; `paid` needs the reference
  and a confirmed availability. The claim's `publication_reward` request completes on `paid`.
- **D-2672** AC14: a scholar report 30 days late places a Hold (kind `documents`, owner Cultural Relations,
  `blocked_types` [`mobility_extension`]); submitting the report lifts it.
- **D-2673** Library clearance: `engine.LINE_PROVIDERS["library"] = "library"` gives every clearance line whose
  template is `library` the automatic provider; a provider may answer `(status, note)` and the note lists the open
  items; returning a book or a deposit re-evaluates the borrower's open lines. `external_catalogue` mode and a
  Library unit switched off answer None → the line waits for a person (PGR-R31, D1.6 b).
- **D-2674** Loan categories: student → students; rank assistant_lecturer / demonstrator → assistant; any other
  rank → staff; no rank → employee. A lost item costs `price × 2 × 1.2`.
- **D-2675** Publication is owned here (B7, D1.1); `govorg_publications` is the table Phase 8 promotion files should
  read (see seams).

## Deviations

- Not built in Phase 10: EthicsApplication, ResearchPlan / ResearchProject / Patent, Seminar and SupervisionMeeting
  records, Agreements / visiting professors (Agreement belongs to B9, Phase 11), LibraryItem ledger, conference
  advances, printable documents of B7 §9, the DOI lookup (manual entry with `manual_entry` true), the reward-scheme
  editor screen and the "try a paper" box on the front (server `POST /schemes/{id}/try` exists), the examiners
  committee wizard and the rule-profile editor screens on the front (server routes exist; the file page shows the
  committee read-only). No PGR-AC needs them.
- Admission (`pg_admission`) is not a front flow: the officer enrolls an admitted person with the three decision
  references (PGR-R1).

## Questions (conservative reading in force)

- **Q-P10-1** Phase 8 builds "the Publication entity with its fields for promotion files" in parallel. Reading:
  `govorg_publications` (this phase) is the owner; Phase 8 should point at it. The integrator reconciles.
- **Q-P10-2** "Double price plus 20 %" read as `price × 2 × 1.2`; could be `price × 2 + price × 0.2`.
- **Q-P10-3** Semester length for the clock (6 months) — the faculty may count academic semesters differently.
- **Q-P10-4** Should council decisions be pulled from the CouncilDecision rows (Phase 3) instead of entered as
  references on each step? Reading: references now (D-2662), wiring later.
- **Q-P10-5** Should the research officer see reward amounts? Reading: no (D-2669).

## Seams for other phases

| Interface | Consumer | Provider phase | Fallback in use |
|---|---|---|---|
| `postgrad.service.FUNDS_PROVIDERS` | reward payment request (PGR-R25, AC12) | 8 (Financial Affairs) | manual answer by a Financial Affairs member |
| `postgrad.service.ENTITLEMENT_SINKS` | defense lines (PGR-R12, AC17) | 8 | lines kept on the committee, Financial Affairs head told |
| `postgrad.service.STAFF_EVENT_SINKS` | "degree awarded" (E2E-10) | 8 (Staff Affairs) | Faculty / Staff Affairs heads told |
| `engine.LINE_PROVIDERS` / `CLEARANCE_PROVIDERS["library"]` | every clearance type with a `library` line (E2E-12, Phase 8 `clearance`) | this phase | — |
| `GovHold` on `mobility_extension` | Staff Affairs' `scientific_mission` / `study_leave` types (Phase 8) should create a MobilityCase on approval | 8 | cases are opened by Cultural Relations by hand |

Engine change (merge carefully with Phase 9, which may also touch clearance): `engine._fan_out` reads
`LINE_PROVIDERS` when a line names no provider; `evaluate_clearance` accepts `(status, note)` and rewrites the note.

## Gaps for Checkpoint 10

- Postgres check of 0247 (RLS policies) — integrator.
- TRACEABILITY rows for PGR-R*/AC* — integrator (test names carry the IDs).
- Front: committee wizard, profile editor, scheme editor screens (server-ready).

## Review (2026-12-16, back 2d0d47a6, D-2676 – D-2679)

Fixed (back):
- HIGH 0247 downgrade dropped tables with rows; now refuses like 0238-0243 / 0248 / 0249 (D-2676).
- HIGH committee approve / defense / outcome ran on a cancelled or suspended file and moved it to `defended`; they now need the committee state, and an outcome before the defence date is 409 `defense_not_held` (D-2679).
- MED reports, extensions, supervisors, courses on an ended file (awarded / cancelled) were accepted; now 409 `pg_state`.
- MED the student and supervisors saw the examiners' pay (`committees[].entitlements`); now null unless Postgraduate staff, leadership or Financial Affairs.
- MED loans, deposits, mobility, supervisors and enrollments took any user id (non-members, user 0) and another org's dept_id; now 422 `person_not_member` / `dept_not_found` (D-2678).
- MED int()/float() casts on body values (months, semesters, n, year, percentile, price, pct, publication_id, calculator input) gave 500s; now coded 422s (D-2677).

Not fixed (low): any member can read reward schemes and try drafts; a self-declared Scopus publication counts toward the PGR-R18 checklist before Research verifies it. No public routes; flag off unchanged (gov_org_ctx gate).

Front follow-up: show `entitlements == null` gracefully; map `defense_not_held`, `person_not_member`, `dept_not_found`, `number_invalid`, `list_invalid`, `publication_invalid` in `orgErrorText`.

Spec: ethics, projects and agreements are NOT required in Phase 10. The Phase 10 row asks for "All PGR ACs; E2E-10, E2E-11, E2E-12 complete"; none of PGR-AC1 … AC17 or E2E-10/11/12 names EthicsApplication, ResearchProject or Agreement (Agreement belongs to B9).
- Follow-up fix (back, D-2679): a self-declared Scopus/WoS paper no longer counts toward PGR-R18 until Research verifies it (`POST /publications/{id}/verify`); the checklist names it «بانتظار التحقق». Front: regenerate `test/contract/api_paths.json`, show `status_ar` and a Verify button for Research.
