# Gov-org — progress (source of truth for state)

Spec: `docs/gov-org/MASTER_SPEC.md`. Session start protocol: this file → Part 0, Part D1, the Parts of the current
phase (spec E2 table) → `DISCOVERY.md` → `OPEN_QUESTIONS.md` → check both repositories → run the tests around the step.

## Where we are

| | |
|---|---|
| Branch | `feature/gov-org` in both repositories, cut from `origin/production` |
| Worktrees | front `D:/platform/nextbrain/nextbrain-front/_wt/gov-front` · back `D:/platform/nextbrain/back/_wt/gov-back` |
| Current phase | **1 — Foundation: structure** (not started) |
| Current step | 1.1 (see "Exact next action") |
| Last commit that closed a step | front: the commit "Gov-org Phase 0: discovery, progress, open questions" (`git log -1 --format=%h -- docs/gov-org/PROGRESS.md`); back: none yet (`6bdcd683` is the base) |
| Feature flag | does not exist yet; nothing is switched on anywhere |
| Decision numbers | none taken yet; reserve the next free `D-` range in `docs/DECISIONS.md` of each repository at step 1.1 |
| Next core Alembic revision | `0237` (head is `0236_exam_gate_shared`) — re-check the head after any rebase |

## Done

| Phase | Step | What | Commit |
|---|---|---|---|
| 0 | Discovery | `DISCOVERY.md` (stack + baseline, domain map, Monitoring & Review deep-dive, UI inventory, concept mapping, risks, adapted plan), `OPEN_QUESTIONS.md`, this file; spec saved as `MASTER_SPEC.md` | front, see above |

### Phase 0 report (Checkpoint 0)

- **Read:** Part 0, A1 §4, A2 §4, B5 §8, B6 §8, Part C §§1–4, D1, E (and A1 §5's catalog table, Part C UX-R30–R35, for the mapping).
- **Finding:** Part A overlaps production features almost entity for entity — Governance (D-057: unified work item, routes, chains, SLA, delegation, forwarding, councils, sessions, agenda, weighted votes, minutes), Institutions S1–S5 + v2 (department catalog of 17 templates, minimum set, core units, heads and acting heads, wizard, health), dean / vice-dean system roles, registrar, timetables, advising, student file, onboarding with documents, append-only audit log, RLS. The job is extension, not a new module beside them.
- **Monitoring & Review** = the Data Lab gradebook (the only marks store) + Exam Engine mark sessions (camera review / import of one column) + Grade Cam (on-device «رصد» / «مراجعة», no gradebook write) + the registrar's final grade. Ten contract items mapped to gaps and additive extensions (DISCOVERY §3.3).
- **Blocking conflicts:** none.
- **Baseline:** DISCOVERY §1.2–1.3.
- **Tests added:** none (documents only). **Acceptance IDs covered:** none.
- **Known limitation:** the back baseline is a representative subset (Q-20).

## Decisions taken (with reasons)

| # | Decision | Reason |
|---|---|---|
| P0-1 | Extend the existing Governance / Institutions tables; new tables (prefix `govorg_`) only for concepts with no owner | spec 0.3.2 and D1.2.7; other production features read those tables |
| P0-2 | New code lives in `back/features/org/govorg/` and `front/lib/features/org/govorg/` (files `go_*`), routes under `…/govorg/…` | `governance/` and `gov_*` names are taken by D-057; a separate folder keeps the flag boundary visible |
| P0-3 | `gov_org_enabled` = per-organization opt-in in `Organization.settings.gov_org.enabled` (default false) + catalog kill switch `org.gov_org` | the platform's flags can only hide; the spec needs default OFF (Q-01) |
| P0-4 | Requests of gov-org organizations are `org_work_items` with `engine = v2`; the legacy `status` is written as a projection of the fourteen statuses | existing lists, badges, inbox and tests keep working (DISCOVERY §5.5) |
| P0-5 | Unit kinds stay `scientific` / `service` in storage; spec names are an API / UI mapping; new short kinds `special_unit`, `committee`, `control` | the column is `VARCHAR(16)` and may not be retyped (Q-04) |
| P0-6 | Positions are new tables whose effect is written through the existing `OrgRoleAssignment` / `OrgDeptMember.is_head` | permission resolution stays in `org_ctx`; no role changes meaning |
| P0-7 | The «الكلية» role home is a new entry in the organization shell; it does not replace the host home | UX-R3 leaves the choice to discovery; least change |
| P0-8 | Gov-org strings are `gov.*` keys in `assets/translation.json` | checkable "every key has Arabic"; one term base for the glossary (Q-03) |
| P0-9 | Journeys: Flutter `integration_test` on Chrome (not CI yet) + a back e2e script + a widget-level test per journey | no E2E framework exists in the project (DISCOVERY §1.5, Q-12) |
| P0-10 | Marks never leave the Data Lab; Control extensions are tables keyed by the Data Lab column with guards inactive for unclaimed columns | B6 §8 mandatory instruction |

## Deviations from the spec (with reasons)

| # | Spec says | Done instead | Reason |
|---|---|---|---|
| — | — | none yet | — |

## Open questions

`docs/gov-org/OPEN_QUESTIONS.md` — Q-01 … Q-20 from Phase 0, all with a conservative reading in force; none blocks.

## Stubs (provider interfaces of D1.6)

| Interface | Consumer phase | Provider phase | Fallback in use |
|---|---|---|---|
| — | — | — | none yet (the first ones appear in Phase 2: fee paid / exempt, budget available, custody clear, medical fitness) |

## Exact next action

**Phase 1, step 1.1 — re-read and plan.** In a session with code rights:

1. Read spec A1 completely (lines 82–339), Part C completely (2307–2645), D1 (2650–2691) and D4 (find `## D4` after line 2691), then DISCOVERY §5 and §7 row "1 Structure".
2. Check both worktrees (`git status`, `git log -3`), rebase on `origin/production` if it moved, and re-check the Alembic head.
3. Ask the lead for the one full back baseline run that Q-20 owes (SQLite job + Postgres job), and record its result in DISCOVERY §1.3.
4. Write the Phase 1 plan here as numbered steps (proposed order: 1.2 flag + `gov_org_ctx` + catalog key; 1.3 additive columns and `govorg_` tables, revision 0237, models; 1.4 unit-template catalog data + bundle loader + alias map; 1.5 units API; 1.6 positions and assignments; 1.7 handler matrix; 1.8 settings store + "needs confirmation" register; 1.9 front building blocks in `lib/design/gov/`; 1.10 shell entry, role home, organization hub, «إدارة الكلية»; 1.11 setup wizard; 1.12 unit shell with the eight tabs; 1.13 demo organization seed; 1.14 tests GOV-AC1–AC4, AC18 and the UX-ACs that apply; 1.15 phase report).
5. Start step 1.2.
