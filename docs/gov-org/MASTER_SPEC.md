# NextBrain — "Government Organization" (Faculty) Module
## Master implementation prompt for Claude Code

> **How to use this file.** Save it in the repository root as `docs/gov-org/MASTER_SPEC.md` and start Claude Code with: *"Read `docs/gov-org/MASTER_SPEC.md` in the order its Part E sets — Part 0, Part D1 and Part E completely now, every other Part completely when its phase lists it — then execute it starting from Part 0. Report at every checkpoint the document defines and continue unless it tells you to stop."* The document is long on purpose. It is the single source of truth: do not summarize it away, do not skip parts, and re-open the relevant Part before you start each phase.

---

# PART 0 — Your role, the mission and the rules of engagement

## 0.1 Your role
You are the lead engineer and product designer extending **NextBrain**, an existing Arabic-first educational platform. You will add a major capability: **a government organization lives inside NextBrain**. Version 1 targets one **Egyptian public-university faculty (كلية)** — reference case: a Faculty of Computers & Information — and the design must scale later to a whole university containing many faculties.

You write production code inside the existing codebase, in its existing stack, style and conventions. You never start a parallel project, never swap the framework, and never rewrite working features.

## 0.2 The mission in one paragraph
A faculty is a living organization: a Dean, Vice Deans, a Faculty Secretary, academic departments, service departments, special units, councils, committees and exam Controls. Today most of their work runs on paper, phone calls and Excel. We give the faculty **one calm workspace** where: the admin sets up the organization in minutes from ready-made templates; every unit has the same simple home with its regulation, services, requests inbox, people and reports; every student, staff member and employee can ask for any service online and follow it like a tracked parcel; any request can be answered, completed, approved, rejected or **referred** to another unit or to a council; and every person has a single 360° file with their full history. It must be so simple that an employee with little computer experience uses it without training, and so well-structured that the Dean sees the whole faculty at a glance.

**Who "the owner" is.** Wherever this document says "the owner" or "the product owner", it means NextBrain's product owner: a faculty member at an Egyptian public Faculty of Computers & Information who described how his faculty works. Some units are pre-selected because he named them; every such choice remains an editable default.

## 0.3 Non-negotiable rules
1. **Discover before you build.** Do Phase 0 (section 0.5) first. Never assume a table, route, component or role exists or does not exist — look.
2. **Extend, do not duplicate.** NextBrain already has users, instructors, students, courses, timetables, advisees, a course "library", roadmap-style plans and a grades **Monitoring & Review service (الرصد والمراجعة)**. Where this spec describes something that already exists, **reuse and extend it**; where names differ, keep the existing names in code and map them (record the mapping in `docs/gov-org/DISCOVERY.md`).
3. **Never break what works.** All new behavior ships behind an organization-level feature flag (`gov_org_enabled`) and per-unit activation. With the flag off, the product behaves exactly as before (if the product has no tenant concept, the flag is global). Changes to existing tables are additive only — new tables, new nullable or defaulted columns; never rename, drop or retype an existing column, and never change what an existing role or permission means — and backfills are idempotent. Existing tests must stay green against the baseline recorded in Phase 0.
4. **Regulation is data, not code.** Egyptian bylaws differ between faculties and change over time. Every rule in this spec carries one of three tags:
   - `[LAW]` — stated by Egyptian law/regulation. Implement as a **seeded default that is still stored as configuration**, with the legal reference kept in the setting's help text. Never hard-code the number.
   - `[DEFAULT]` — a sensible default the organization admin can change.
   - `[DESIGN]` — our product decision; implement as written.
5. **Arabic-first, RTL-first.** Every user-facing string is Arabic, in the formal administrative register used in Egyptian public universities (فصحى إدارية مصرية). Use the exact Arabic terms given in this spec. Put all strings in the existing i18n mechanism (add English as a secondary locale if the product already has it). Code, identifiers, comments and commit messages are English.
6. **Simplicity is a feature with acceptance tests.** Follow Part C (design system) literally. No screen may ship with ad-hoc layout. If a requirement seems to need a complicated screen, split it into steps.
7. **Security and privacy by default.** Server-side authorization on every endpoint; unit-scoped data isolation; field-level protection for sensitive data (national ID, medical, social-research, disciplinary, salary); full audit trail; compliance with Egypt's Personal Data Protection Law 151/2020 principles.
8. **No invented facts.** If you need a legal value, a form number or a workflow step that this spec does not give, do not guess: make it a configurable field with an empty/neutral default and list it in `docs/gov-org/OPEN_QUESTIONS.md`.
9. **Zero-error bar.** No phase is done until: migrations run cleanly up and down (or, where the migration tool has no down step, a tested rollback procedure exists), type-check/lint pass, new unit + integration tests pass, the phase's acceptance criteria are demonstrated, there are no console errors on the new screens, and seed data loads on a fresh database.
10. **When this document and the codebase conflict**, the codebase's architecture wins for *how*; this document wins for *what*. When two parts of this document seem to conflict, Part D1 decides; where D1 is silent, the more specific part wins; log the conflict in `OPEN_QUESTIONS.md` and continue with the most conservative reading.

## 0.4 Vocabulary used throughout (fixed core concepts)
| Concept | Arabic UI term | Meaning |
|---|---|---|
| Organization | المؤسسة / الكلية | The faculty (tenant). Later: University → Faculty. |
| Unit | وحدة تنظيمية | Any box in the structure. Kinds: academic department (قسم علمي), service department (إدارة / قسم خدمي), special unit (وحدة), council (مجلس), committee (لجنة), control (كنترول). |
| Unit Template | قالب وحدة | A ready-made unit definition from the catalog (services, request types, roles, pages, regulation text). |
| Position | منصب | A seat in the structure (Dean, Vice Dean, Faculty Secretary, Unit Head…). People hold positions for a period. |
| Delegation | تفويض | A scoped, time-boxed, revocable grant of authority from a position holder to another person. |
| Service | خدمة | Something a unit offers to people. |
| Request | طلب | A person's application for a service. Complaints (شكوى) and grievances (تظلم) are request categories. |
| Referral | إحالة | Sending a request to another unit or to a council for action or decision. |
| Regulation & Guide | اللائحة والدليل | The unit's editable page: what it does, what it requires. |
| Person 360 | الملف الشامل | One profile aggregating a person's data, documents and history across all units. |

## 0.5 Phase 0 — Codebase discovery (mandatory, before any code)
Produce `docs/gov-org/DISCOVERY.md` containing:
1. **Stack map**: languages, frameworks, package manager, database and ORM/migration tool, API style (REST/GraphQL/RPC), state management, UI component library, styling/design tokens, RTL handling, i18n library, file storage, background jobs/queues, notification channels, PDF/print generation, test frameworks, CI scripts, environment/config handling; and the **baseline** before any change: the results of type-check, lint and the full test suite with every failure listed, whether migrations can roll back, and the current landing page and navigation.
2. **Domain map**: existing models for users and their types, authentication, roles/permissions, tenants/organizations (if any), academic structures (programs, departments, courses, terms, sections), timetable, advising, library, roadmap, grades and the **Monitoring & Review** service — with file paths.
3. **Monitoring & Review deep-dive**: its data model, screens, permissions, entry and review steps, and extension points. Chapter B6 (Controls and Examinations) integrates with it; write down exactly how.
4. **UI inventory**: layout shell, navigation, existing cards/tables/forms/modals/wizards, the bookshelf/library, roadmap and "statistics book" components, color/typography tokens, icon set.
5. **Concept mapping table**: each concept in section 0.4 and each entity in Part A → existing model to reuse / extend, or "new".
6. **Risks & conflicts** with this spec, and your proposed resolution.
7. **Implementation plan**: the phases of Part E adapted to this codebase (files to add/change per phase).

**Checkpoint 0:** show the summary of `DISCOVERY.md` and the adapted plan, then continue to Phase 1 unless a blocking conflict was found (a blocking conflict = the spec cannot be implemented without destroying or rewriting an existing feature).

## 0.6 Working method for every phase
For each phase in Part E, in this order: (1) re-read the relevant Parts; (2) write a short phase plan in `docs/gov-org/PROGRESS.md`; (3) data model + migrations + seeds; (4) server logic with authorization and validation; (5) UI following Part C; (6) tests — unit for rules, integration for workflows, at least one end-to-end happy path per screen group; (7) self-review against the phase's acceptance criteria and the global Definition of Done (Part E); (8) update `PROGRESS.md` (done / decisions / open questions); (9) commit with a clear message. Keep changes small and reviewable. Never leave TODOs that hide missing behavior — either implement or log an open question.

## 0.7 Structure of this document
- **Part A — Platform foundation**
  - **A1** Organization, Setup Wizard, Unit Template Catalog, Positions & Delegation, Councils & Committees.
  - **A2** Unified Request & Complaint Engine, Correspondence & Archive, Legal Affairs, Quality Assurance, Person 360 & Data Protection.
- **Part B — Unit modules**
  - **B1** Personnel Affairs and Teaching-Staff Affairs · **B2** Financial Affairs · **B3** Procurement and Warehouses · **B4** Student Affairs · **B5** Academic Departments, Course Registration, Academic Advising, IT Unit · **B6** Examination Controls and Examinations · **B7** Postgraduate Studies, Scientific Research, Cultural Relations, Library · **B8** Spaces & Laboratories, Maintenance, Planning & Timetabling · **B9** Student Life, Medical, Graduates, Community Service, Green Office, Crisis Management, Protected Support.
- **Part C — Design System and UX Rules** (binding for every screen of Parts A and B).
- **Part D — Integration**: precedence rules, registries, end-to-end journeys, seed and demo data, cross-cutting engineering requirements, traceability.
- **Part E — Delivery plan**, Definition of Done, test strategy.

Every chapter of Parts A and B has the same twelve sections: 1 purpose and real-world context · 2 signature ideas · 3 roles and permissions · 4 data entities and state machines · 5 services and request types · 6 screens · 7 business rules (IDs `XXX-R…`) · 8 integrations and notifications · 9 reports, KPIs and printable documents · 10 edge cases and acceptance criteria (IDs `XXX-AC…`) · 11 glossary · 12 assumptions to confirm with the faculty. Section 2 is not decoration: the "signature ideas" are required features and define the character of the module. Section 12 feeds the "needs confirmation" register (Part D1.8).

Chapters cite each other by topic or by older working names (for example "the Request Engine chapter", "the Control chapter", "the registration chapter"). Resolve such mentions through this list and the registries in Part D2; where a cross-reference is unclear, Part D1 decides which chapter wins.

---

# PART A — Platform foundation

## A1 — Organization, Setup Wizard, Unit Template Catalog, Positions & Delegation, Councils & Committees (المؤسسة — معالج الإعداد — كتالوج الوحدات — المناصب والتفويض — المجالس واللجان)

### 1. Purpose and real-world context
This chapter is the foundation: the Organization (الكلية), its Setup Wizard (معالج الإعداد), the Unit Template Catalog (كتالوج الوحدات), Positions (المناصب), Delegation (التفويض) and councils and committees (المجالس واللجان).

Law 49/1972 fixes the skeleton. The Dean (العميد) runs the faculty's scientific, administrative and financial affairs (art. 44) and executes Faculty Council decisions (art. 42). Two Vice Deans (الوكلاء) assist him — education and students; postgraduate studies and research — and a third for community service and environment may be appointed (art. 47). The Faculty Council (مجلس الكلية, arts. 40–41) and each Department Council (مجلس القسم, arts. 52–55) decide or propose most academic matters; the executive regulation (Presidential Decree 809/1975, arts. 26–49) sets their committees and meeting rules. The Faculty Secretary (أمين الكلية) appears in neither text; job-description manuals place him at the top of the administrative staff, under the Dean.

Real faculties add administrative departments (إدارات), special units (وحدات), exam Controls (كنترولات) and centres whose names and reporting lines differ between faculties.

Pain points: the structure lives in accreditation PDFs; nobody can list who is delegated what, or until when; council topics travel as paper memos, minutes are typed afterwards, rotating seats are recomputed by hand, and decisions go untracked.

### 2. Signature ideas
- **Faculty in fifteen minutes.** The wizard arrives with the Egyptian catalog pre-ticked; the admin only un-ticks, renames and names heads.
- **The faculty building (مبنى الكلية).** The org chart is five fixed lanes — Dean, three Vice Deans, Faculty Secretary — plus the sixth band «المجالس واللجان» of the UX chapter's organization hub. Each Unit is a door whose nameplate carries its head's name; an unlit nameplate means a vacant head.
- **One switch per unit.** A single on/off switch that explains its consequences before acting.
- **Merge, don't lose.** One Unit may host several templates (e.g., postgraduate studies + research + cultural relations), so faculties that combine offices keep every service.
- **Delegation card (بطاقة التفويض).** Drawn with the UX chapter's Key-with-tag metaphor (مفتاح التفويض). Three questions: to whom, what, until when. A permanent banner and a stamp on every resulting action show whose authority is used.
- **Absence switch.** Marking a holder absent activates the pre-set substitute, labelled "قائم بعمل".
- **"Who receives what" grid (من يستقبل ماذا).** The head ticks which member handles which request and complaint types.
- **Councils that run themselves.** Referrals land in the council inbox, the agenda is built by ordering cards, attendance is tapped on a round table with a live quorum bar, minutes are generated, and each decision returns to its request.

### 3. Roles and permissions
Permission bundles (the only delegable units of authority): `org.structure.manage`, `positions.assign`, `delegation.grant`, `unit.manage`, `unit.members.manage`, `unit.handlers.assign`, `unit.regulation.edit`, `unit.services.edit`, `requests.handle`, `requests.decide`, `requests.refer`, `documents.sign`, `council.manage`, `council.agenda.prepare`, `council.minutes.sign`, `reports.view`, `audit.view`.

| Role (key) | Held by | Can view | Can do | Delegable by unit head? |
|---|---|---|---|---|
| `org_admin` (مدير المؤسسة) | Dean and Vice Deans, by Position | Everything, within GOV-R13 and the sensitivity levels (REQ-R31) | All bundles on the whole Organization; grant Delegations | — |
| `founding_admin` (مسؤول الإعداد) | Person invited by the platform operator | Structure, catalog, positions | Run the wizard; `org.structure.manage`, `positions.assign` | No; ends automatically (GOV-R21) |
| `faculty_secretary` (أمين الكلية) | Holder of that Position | All Units in his lane | `unit.manage`, `unit.members.manage`, `reports.view` on his lane | No |
| `unit_head` (رئيس الوحدة) | Head of a Unit | Own Unit and descendants | All `unit.*` and `requests.*` bundles and `documents.sign` there | Source of the delegations below: he grants the four request capabilities through the grid «من يستقبل ماذا», and the other bundles of the `unit_member` row through a Delegation limited to his own Unit and to bundles he holds — the only use of `delegation.grant` outside `org_admin` |
| `unit_deputy` (نائب رئيس الوحدة) | Member named by the head | Own Unit | Everything the head can, only while the head is marked absent | Yes (naming the deputy) |
| `unit_member` (عضو الوحدة) | Staff of the Unit | Unit home, own work items | Only what the grid or a Delegation grants | Yes: any `requests.*` bundle, `documents.sign`, `unit.members.manage`, `unit.handlers.assign`, `unit.regulation.edit`, `unit.services.edit` |
| `council_chair` (رئيس المجلس) | Chair by Position | Whole council | Approve agenda, open/close session, record votes, sign minutes | No |
| `council_secretary` (أمين المجلس) | Member chosen yearly | Whole council | Prepare agenda, attendance, draft and co-sign minutes | No |
| `council_clerk` (سكرتير المجلس) | Staff of the Councils Secretariat | Whole council | Clerical preparation; no vote, no signature | Yes (by the Secretariat head) |
| `council_member` (عضو المجلس) | Seat holder | Agenda, attachments, minutes | Comment, declare conflict, vote | No |
| `council_guest` (مدعو) | Person invited to items | Invited items only | Speak; never counted or voting | No |
| `auditor` (مراجع) | Named by an `org_admin` | Structure, positions, delegations, audit log | Nothing | No |
| `dpo` (مسؤول حماية البيانات) | Person named by the Dean | AuditLog, AccessLog, consents, breach register | Data-subject requests, breach procedure, retention, break-glass (Request Engine chapter) | No |

### 4. Data entities and state machines
All entities carry `organization_id`; Organization has a nullable `parent_organization_id` for the later University > Faculty level.

- **Organization** — kind (`faculty` in version 1; `university` and other government bodies reserved), Arabic/English name, university, logo, academic-year start, default academic-department head title, council numbering policy. Status: `draft` (مسودة) → `in_setup` (قيد الإعداد) → `active` (مفعّلة) → `archived` (مؤرشفة).
- **Unit Template** (catalog entry, read-only, versioned) — key, names, kind, default lane, default head title, mission, default state, multi-instance flag (several Units may be created from it), bundle supplied by its Part B chapter (services, request types, roles, pages, Regulation & Guide text).
- **Unit** (core concept) adds — `template_keys[]` (empty = custom; several = merged), parent Unit, `lane` (supervising Position), `head_title_label`, short unique `code` (the `{UnitCode}` of Request numbers), visibility flag `restricted` (GOV-R13), and for Controls the bound level, programme or department. Status: `planned` (مخططة) → `active` (مفعّلة) ⇄ `suspended` (موقوفة) → `archived` (مؤرشفة); `planned` → `archived` allowed.
- **Position** (منصب) — key, title label, Unit (null for Dean, Vice Deans, Faculty Secretary), role granted, single-holder flag, substitute rule (`statutory` | `named_deputy` | `none`), seniority order, legal-basis text.
- **PositionAssignment** (شغل المنصب) — person, Position, basis `appointed` (معيّن) | `acting` (قائم بعمل) | `assigned` (مكلّف), decision number/date/issuer, file, start, end, absence periods; each absence creates an acting period (فترة قيام بالعمل) for the substitute. Status: `scheduled` (مجدول) → `active` (سارٍ) → `ended` (منتهٍ) | `revoked` (ملغى).
- **UnitMembership** (عضوية الوحدة) — person, Unit, job title, start, end; `active` → `ended`; one person may belong to several Units.
- **HandlerMatrix** (توزيع الاختصاص; the single work-distribution entity, specified in the Unified Request Engine chapter §4.4) — Unit, member, scope (all | listed request types | complaints), capabilities (`requests.handle`, `requests.decide`, `requests.refer`, `documents.sign`), start, end. The Unified Request Engine routes work by it.
- **Delegation** (تفويض) — delegator PositionAssignment, delegate, scope (`org` | Unit with descendants), bundles, start, mandatory end, reason, decision number, file. Status: `draft` (مسودة) → `scheduled` (مجدول) → `active` (سارٍ) ⇄ `suspended` (موقوف); from any of these → `expired` (منتهٍ) | `revoked` (ملغى).
- **CouncilProfile** (Units of kind `council`/`committee`) — parent council, permanent or temporary with end date, meeting frequency, quorum and voting rules, seat classes, notification deadline and recipient, higher body.
- **CouncilMembership** (عضوية المجلس) — person, capacity (chair | secretary | member | external), basis `ex_officio` (بحكم المنصب) | `rotation` (بالتناوب) | `appointed` (بقرار), rank, voting right, term start/end.
- **Session** (جلسة) — number, academic year, date, time, place, type ordinary (عادية) | extraordinary (طارئة). Status: `draft` (قيد الإعداد) → `agenda_approved` (جدول الأعمال معتمد) → `in_session` (منعقدة) → `minutes_draft` (المحضر قيد الإعداد) → `minutes_signed` (المحضر موقّع) → `closed` (مغلقة). From `draft` or `agenda_approved`: → `postponed` (مؤجلة) → `draft` with a new date, or → `cancelled` (ملغاة), which returns its items to the inbox.
- **AgendaItem** (موضوع) — source (Request Engine CouncilMemo | unit memo | chair | committee recommendation | member request | carried over), presenting Unit, competence reference, summary, attachments, order, `restricted_to_ranks`. Status: `proposed` (وارد) → `accepted` (مدرج) | `returned` (معاد إلى الجهة) | `held` (مرجأ); `held` → `proposed` in the next session; `accepted` → `decided` (تم البت); `returned` is final (the sender resubmits); `proposed`, `accepted` or `held` → `withdrawn` (مسحوب) when the sender recalls the memo or the applicant cancels the request before the session starts.
- **CouncilDecision** (قرار المجلس) — number `session/item`, text, outcome `approved` (موافقة) | `rejected` (رفض) | `deferred` (تأجيل) | `referred_to_committee` (إحالة إلى لجنة) | `raised_to_higher_council` (رفع إلى مجلس أعلى) | `noted` (أحيط المجلس علمًا), votes for/against/abstaining, executing Unit, due date. Status: `issued` (صادر) → optional `awaiting_higher_approval` (بانتظار اعتماد جهة أعلى; when the higher body refuses, → `not_ratified` (لم يُعتمد), final, written to the request timeline) → `in_execution` (قيد التنفيذ) → `executed` (نُفِّذ); `issued` → `no_action_needed` (لا يتطلب تنفيذًا); any open status → `overturned` (ملغى بقرار لاحق).
- **AttendanceRecord** — `present` (حاضر) | `apology` (معتذر) | `absent` (غائب) | `not_eligible` (لا يحضر هذا الموضوع). **Minutes** (محضر) — generated document, versions, both signatures, notification date, ratifying session.
- **Audit trail** — every action in this chapter writes to the shared **AuditLog** defined in the Unified Request Engine chapter (actor, position, on-behalf-of Delegation or acting period, action, target, before→after, time); no private log is kept.

### 5. Services and request types
In place of request types, this chapter owns the **Unit Template Catalog**, the single authoritative list of unit templates. Other chapters reference Units only by these keys and attach their services and request types to them; a service resolves to whichever active Unit hosts its template key (GOV-R14).

Lanes: **D** Dean; **VE** Vice Dean for Education and Student Affairs (وكيل الكلية لشؤون التعليم والطلاب); **VP** Vice Dean for Postgraduate Studies and Research (وكيل الكلية لشؤون الدراسات العليا والبحوث); **VC** Vice Dean for Community Service and Environment Development (وكيل الكلية لشؤون خدمة المجتمع وتنمية البيئة); **FS** Faculty Secretary. Lane and head title are editable defaults. Default states: **on** (pre-ticked); **on★** (pre-ticked because the owner listed it, although not universal); **optional**; **locked** (cannot be switched off); **auto** (created by the system); **on demand**. Instances: **multi** means several Units may be created from the template.
Templates that no later chapter specifies — `dean_office`, `vice_dean_office`, `public_relations`, `decision_support`, `elearning`, `student_support`, `journal`, `innovation`, `ohs`, `training_unit`, `admin_affairs`, `security`, `support_services`, `special_nature_unit`, `custom_unit` — ship the standard skeleton only (the eight fixed tabs, the generic request and complaint types, an empty Regulation & Guide page), exactly as GOV-R12 describes for a custom Unit. `council_secretariat` adds only the `council_clerk` role. `scientific_conference`, `program_board`, `qa_board` and `adhoc_committee`, like every standing committee, use this chapter's council machinery and nothing else. `treasury` and `entitlements` host the matching Financial Affairs desks, and `graduates_affairs` and `international_students` the matching Student Affairs services, when switched on (GOV-R14); otherwise those stay in the parent Unit.

| Arabic name | Key | Kind | Lane | Default head title | Mission | Default | Instances |
|---|---|---|---|---|---|---|---|
| مجلس الكلية | `faculty_council` | council | D (chair) | رئيس المجلس | Supreme faculty body; competences of Law 49/1972 art. 41 | locked | single |
| مجلس القسم | `department_council` | council | department head (chair) | رئيس مجلس القسم | Department policy and proposals (arts. 52–55) | auto, one per academic department | multi (one per academic department) |
| لجنة شؤون التعليم والطلاب | `education_students_committee` | committee | under `faculty_council`; VE chairs | رئيس اللجنة | Transfers, excuses, training, results (Reg. art. 28) | on | single |
| لجنة الدراسات العليا والبحوث | `postgraduate_research_committee` | committee | under `faculty_council`; VP chairs | رئيس اللجنة | Postgraduate and research plan, thesis committees (Reg. art. 29) | on | single |
| لجنة المختبرات والأجهزة العلمية | `labs_devices_committee` | committee | under `faculty_council`; VE chairs | رئيس اللجنة | Lab programme, shared devices, lab budget (Reg. art. 30) | on | single |
| لجنة العلاقات العلمية والثقافية الخارجية | `cultural_relations_committee` | committee | under `faculty_council`; VP chairs | رئيس اللجنة | Missions, study leave, conferences (Reg. art. 31) | on | single |
| لجنة المكتبات | `libraries_committee` | committee | under `faculty_council`; VP chairs | رئيس اللجنة | Authorship plan, library budget (Reg. art. 32) | on | single |
| لجنة خدمة المجتمع وتنمية البيئة | `community_environment_committee` | committee | under `faculty_council`; VC chairs | رئيس اللجنة | Community programmes, special-nature units (Reg. art. 32 bis) | on | single |
| لجنة الجداول الدراسية | `timetable_committee` | committee | under `faculty_council`; VE chairs | رئيس اللجنة | Drafts and reviews the teaching timetable each term with `planning_timetabling` | on when `planning_timetabling` is on | single |
| مجلس تأديب الطلاب | `student_disciplinary_board` | council | D (chair) | رئيس المجلس | Student discipline (Law art. 183); restricted | optional | single |
| المؤتمر العلمي (للكلية / للقسم) | `scientific_conference` | council | D / department head | رئيس المؤتمر | Yearly academic review (arts. 48–50, 61–63) | optional | multi (faculty + one per department) |
| مجلس إدارة البرنامج الخاص | `program_board` | council | D (chair) | رئيس المجلس | Governs one fee-paying programme | optional | multi |
| مجلس إدارة وحدة ضمان الجودة | `qa_board` | council | under `quality_assurance`; D chairs | رئيس المجلس | Governs the quality unit | optional | single |
| لجنة أخلاقيات البحث العلمي | `research_ethics_committee` | committee | VP | رئيس اللجنة | Ethical review of research | optional | single |
| لجنة مؤقتة | `adhoc_committee` | committee | any council | رئيس اللجنة | Time-limited task; auto-archives | on demand | multi |
| قسم علمي | `academic_department` | academic_department | D | رئيس مجلس القسم (configurable) | Teaching, research and staff of one discipline | on: `dept_cs` علوم الحاسب, `dept_is` نظم المعلومات, `dept_it` تكنولوجيا المعلومات; optional: `dept_se` هندسة البرمجيات, `dept_ai` الذكاء الاصطناعي, `dept_basic_sciences` العلوم الأساسية, `dept_scientific_computing` الحسابات العلمية, `dept_or_ds` بحوث العمليات ودعم القرار; custom names allowed | multi |
| مكتب العميد | `dean_office` | service_department | D | مدير المكتب | Dean's correspondence, appointments, follow-up | on | single |
| مكتب وكيل الكلية | `vice_dean_office` | service_department | its Vice Dean | مدير المكتب | Vice Dean's secretariat; one per Vice Dean | optional | multi (one per Vice Dean) |
| وحدة ضمان الجودة | `quality_assurance` | special_unit | D | مدير الوحدة | Accreditation, internal review, evidence | on | single |
| وحدة تكنولوجيا المعلومات | `it_unit` | special_unit | D | مدير الوحدة | Portal, networks, accounts, digital services | on | single |
| العلاقات العامة والإعلام | `public_relations` | service_department | D | مدير الإدارة | News, protocol, visitors | optional | single |
| الشؤون القانونية | `legal_affairs` | service_department | D | مسؤول الشؤون القانونية | Liaison with university legal affairs; investigations register; restricted | optional | single |
| وحدة دعم اتخاذ القرار | `decision_support` | special_unit | D | مدير الوحدة | Statistics for leadership | optional | single |
| شؤون الطلاب (شؤون التعليم والطلاب) | `student_affairs` | service_department | VE | مدير الإدارة | Enrollment, student files, statements, transfers | on | single |
| شؤون الخريجين (الشهادات) | `graduates_affairs` | service_department | VE, child of `student_affairs` | رئيس القسم | Graduation certificates and graduate records | optional (merged into `student_affairs` by default) | single |
| رعاية الشباب | `youth_welfare` | service_department | VE | مدير الإدارة | Student activities; hosts the Social Solidarity Fund (صندوق التكافل الاجتماعي) and the student union | on | single |
| اتحاد الطلاب | `student_union` | committee | VE, child of `youth_welfare` | رائد الاتحاد | Elected student union and its committees | optional | single |
| وحدة الإرشاد الأكاديمي | `academic_advising` | special_unit | VE | مدير الوحدة | Advisors, registration guidance, advising follow-up | on | single |
| شؤون الامتحانات | `examinations` | special_unit | VE | منسق الامتحانات | Exam timetable, halls and committees, invigilation, seat numbers | on★ | single |
| الكنترول | `control` | control | VE (postgraduate Controls: VP); child of `examinations` when that Unit is active | رئيس الكنترول | Secret numbering, marks recording and results; the admin creates N Controls, each bound to a level, programme or department | on, one per level | multi |
| خدمات المعامل والمدرجات والقاعات | `spaces_labs` | service_department | VE | مدير المعامل | Register, readiness and booking of labs, halls and rooms | on | single |
| وحدة التخطيط والجداول الدراسية | `planning_timetabling` | special_unit | VE | مدير الوحدة | Teaching timetable, capacity and long-range plans | on★ | single |
| وحدة القياس والتقويم | `measurement_evaluation` | special_unit | VE | مدير الوحدة | Question banks, exam quality, result analysis | on | single |
| وحدة التعليم الإلكتروني | `elearning` | special_unit | VE | مدير الوحدة | E-courses and learning platforms | optional | single |
| مكتب التدريب الميداني | `field_training` | special_unit | VE | مشرف التدريب | Summer and field training placements | optional | single |
| وحدة الدعم الطلابي | `student_support` | special_unit | VE | مدير الوحدة | Struggling and outstanding students | optional | single |
| وحدة دعم الطلاب ذوي الإعاقة | `disability_support` | special_unit | VE | منسق الوحدة | Faculty contact point for the university centre; accommodations; restricted | optional | single |
| وحدة رعاية الطلاب الوافدين | `international_students` | special_unit | VE | مدير الوحدة | International students' follow-up | optional | single |
| الدراسات العليا | `postgraduate_studies` | service_department | VP | مدير الإدارة | Postgraduate admission, registration, theses, degrees | on | single |
| البحوث العلمية | `scientific_research` | service_department | VP | رئيس القسم | Research plan, projects, publication support | on★ | single |
| العلاقات الثقافية | `cultural_relations` | service_department | VP | رئيس القسم | Missions, scholarships, conferences, agreements | on★ | single |
| المكتبة | `library` | service_department | VP | مدير المكتبة | Collections, lending, theses deposit | on | single |
| المجلة العلمية | `journal` | special_unit | VP | مدير التحرير | Faculty scientific journal | optional | single |
| وحدة الابتكار وريادة الأعمال | `innovation` | special_unit | VP | مدير الوحدة | Innovation and start-up support | optional | single |
| خدمة المجتمع وتنمية البيئة | `community_service` | service_department | VC | مدير المكتب | Community plan, convoys, events, agreements | on | single |
| وحدة متابعة الخريجين | `alumni` | special_unit | VC | مدير الوحدة | Alumni tracking and employment | on | single |
| وحدة إدارة الأزمات والكوارث | `crisis_management` | special_unit | VC | مدير الوحدة | Risk register, evacuation plans, drills | on | single |
| المكتب الأخضر | `green_office` | special_unit | VC | مدير المكتب | Sustainability practices and awareness | on★ | single |
| العيادة الطبية (الوحدة الطبية) | `medical_clinic` | service_department | VC | مدير العيادة | First aid, visits, medical referrals and excuses; restricted | on★ | single |
| وحدة السلامة والصحة المهنية | `ohs` | special_unit | VC | مسؤول الوحدة | Workplace safety and civil protection | optional | single |
| وحدة ذات طابع خاص (مثل مركز الاستشارات) | `special_nature_unit` | special_unit | VC | مدير المركز | Self-financed centre offering paid consulting or training; minimal generic template: fixed skeleton, generic request and complaint types, no specific modules | optional | multi |
| وحدة التدريب والتوجيه الوظيفي | `training_unit` | special_unit | VC | مدير الوحدة | Training courses and career guidance | optional | single |
| وحدة مناهضة العنف ضد المرأة (نقطة اتصال الكلية) | `anti_violence` | special_unit | VC | منسق الوحدة | Faculty contact point for the university unit; restricted | optional | single |
| أمانة المجالس | `council_secretariat` | service_department | FS | رئيس القسم | Clerical support for councils and committees | on | single |
| شؤون العاملين | `staff_affairs` | service_department | FS | مدير الإدارة | Employees' files, leave, statements | on | single |
| شؤون أعضاء هيئة التدريس | `faculty_affairs` | service_department | FS | رئيس القسم | Teaching and assistant staff files, promotions, leave | on | single |
| الشؤون المالية | `financial_affairs` | service_department | FS | مدير الإدارة | Budget, accounts, fees, disbursement | on | single |
| الخزينة | `treasury` | service_department | FS, child of `financial_affairs` | رئيس الخزينة | Receipts and payments | optional | single |
| الاستحقاقات | `entitlements` | service_department | FS, child of `financial_affairs` | رئيس القسم | Salaries, allowances, rewards | optional | single |
| المشتريات (التوريدات) | `procurement` | service_department | FS | رئيس القسم | Purchasing and supply procedures | on | single |
| المخازن | `warehouses` | service_department | FS | رئيس المخازن | Stock, custody, issue permits | on | single |
| الصيانة (الشؤون الفنية والهندسية) | `maintenance` | service_department | FS | رئيس القسم | Fault reports, preventive and external repair | on | single |
| السكرتارية والأرشيف (الصادر والوارد) | `secretariat_archive` | service_department | FS | رئيس القسم | Registered correspondence and archive | on | single |
| الشؤون الإدارية | `admin_affairs` | service_department | FS | مدير الإدارة | General administrative services | optional | single |
| الأمن | `security` | service_department | FS | مدير الأمن | Gates and premises security | optional | single |
| الخدمات المعاونة | `support_services` | service_department | FS | رئيس القسم | Cleaning, messengers | optional | single |
| وحدة خدمية مخصصة | `custom_unit` | service_department or special_unit | chosen | chosen | Brand-new unit created by an admin: standard skeleton, no specific modules | on demand | multi |

### 6. Screens
1. **Setup Wizard (معالج إعداد الكلية)** — seven steps on a right-hand step rail, each saved on leaving: ① بيانات الكلية ② القيادات (Dean, Vice Deans, Faculty Secretary: person, decision number/date/issuer; "شاغر" allowed) ③ الأقسام العلمية ④ الإدارات ⑤ الوحدات والكنترولات ⑥ المجالس واللجان ⑦ المراجعة والتشغيل. Steps ③–⑥ show catalog rows (form rows, not UX-R16 tiles) grouped by lane, each showing only a switch, the name and a head picker — rename, head title and "دمج مع…" open under «خيارات إضافية» — and, on multi-instance rows, "+ إضافة أخرى"; the last row is "+ وحدة مخصصة". The primary button names the next step ("التالي: الإدارات"). Empty state: defaults pre-ticked. Errors: duplicate name inline; step ⑦ lists headless units as warnings, not blockers.
2. **Faculty building (الهيكل التنظيمي)** — five lanes plus the «المجالس واللجان» band, as door tiles; a tile opens its Unit, whose Overview lists child Units (a tile is one link, UX-R16). Filter by kind. Actions: open, move (pick a new parent or lane from a list; no dragging), print. Empty lane: "لا توجد وحدات في هذا القطاع".
3. **Unit catalog (كتالوج الوحدات)** — the same tiles after setup: switch on/off, add from catalog, "+ وحدة مخصصة", merge. Switching off opens a short Flow, not a dialog (UX-R24), with a consequence sheet (open requests, child Units, members) offering the choices of GOV-R15.
4. **Unit › Members and permissions (الأعضاء والصلاحيات)** — tab ① الأعضاء: table with add/end and "تعيين نائب"; tab ② من يستقبل ماذا: a grid with the Unit's request types as rows (grouped "الطلبات" and "الشكاوى والتظلمات") and members as columns; each cell holds four independent ticks — يستقبل ويرد / يعتمد / يحيل / يُصدر (the HandlerMatrix capabilities `requests.handle`, `requests.decide`, `requests.refer`, `documents.sign`); "تحديد الكل" per row and column. To keep the grid light, a cell shows the single tick «يستقبل ويرد» first and the other three under «خيارات إضافية»; three one-click presets per member — «استقبال ورد»، «استقبال واعتماد»، «كل الصلاحيات» — fill a whole column. Empty state: "كل الطلبات تصل إلى رئيس الوحدة".
5. **Positions (المناصب)** — table: position, holder, basis, end date. Actions: تعيين, إنهاء, تسجيل غياب (from–to, shows who will act), السجل. Vacant rows are highlighted.
6. **Delegations (التفويضات)** — tabs "تفويضاتي" / "مفوَّض إليّ" / "كل التفويضات" (org admins, auditor). Cards show delegate, scope, bundles and a countdown. "تفويض جديد" asks the three questions, with presets "إدارة المؤسسة كاملة", "إدارة وحدة محددة", "صلاحيات محددة". Actions: تجديد, إلغاء (reason required). Empty: "لا توجد تفويضات سارية".
7. **Effective access (لماذا يملك هذه الصلاحية؟)** — per person, each permission with its source: Position, grid, Delegation number or acting period.
8. **Council home (المجلس)** — the fixed unit rail (UX-R5: members are tab ⑥ «الأعضاء والصلاحيات», the regulation is tab ② «اللائحة والدليل») plus three unit-specific tabs: الجلسات، وارد المجلس، القرارات والمتابعة.
9. **Session workspace (الجلسة)** — vertical tabs: جدول الأعمال (order cards with up/down arrows; accept, return, hold), الحضور (round table of seats tapped حاضر/معتذر/غائب with quorum bar "الحضور 11 من 20 — النصاب مكتمل"), المداولة والقرارات (one item per page, six outcome buttons, "بالإجماع" or vote counts), المحضر (preview, sign), الإبلاغ والمتابعة. Error: opening without quorum shows "النصاب غير مكتمل" with "تأجيل الجلسة".
10. **Decision follow-up board (متابعة القرارات)** — columns صادر / بانتظار اعتماد / قيد التنفيذ / نُفِّذ, overdue cards flagged "متأخر".
11. **Audit log (سجل الإجراءات)** — filter by person, Unit, Delegation, date; export.

### 7. Business rules
**Structure and positions**
- **GOV-R1** `[LAW]` Appointing authorities, seeded as default issuer text and never enforced: the Dean by decree of the President of the Republic from three professors nominated by a specialised committee (Law 49/1972 art. 43 as amended by Decree-Law 52/2014); Vice Deans (art. 47) and department heads (art. 56, from the three most senior professors) by the University President, three years renewable once.
- **GOV-R2** `[LAW]` The third Vice Dean is optional (art. 47); a faculty may have a single Vice Dean holding both statutory portfolios (Reg. art. 36). `[DESIGN]` A lane without a Position is hidden and its Units display under the Dean; one person may hold two lanes.
- **GOV-R3** `[LAW]` When the Dean is marked absent, the more senior of the two statutory Vice Deans acts (art. 47); an org admin enters the seniority order.
- **GOV-R4** `[LAW]` With fewer than three professors the most senior heads the department; with none, the most senior assistant professor performs the head's work (art. 56); with neither rank, the Dean or a Vice Dean chosen by the Faculty Council chairs the Department Council (Reg. art. 38).
- **GOV-R5** `[DEFAULT]` The academic-department head title is one Organization setting (seed "رئيس مجلس القسم"; suggestions رئيس القسم، المشرف على القسم، مدير البرنامج), overridable per department; every Unit's `head_title_label` is free text.
- **GOV-R6** `[DESIGN]` Each active Unit has exactly one head Position; without an active assignment it is flagged vacant (شاغر) and its inbox goes to the lane supervisor (the Request Engine chapter's "Supervising Position").
- **GOV-R7** `[DESIGN]` Replacing a head transfers open work to the successor; history keeps the former head's name.
- **GOV-R8** `[DEFAULT]` Absence of any other head activates the named deputy; with none, the lane supervisor.

**Catalog and units**
- **GOV-R9** `[DESIGN]` Catalog keys are immutable; renaming a Unit never changes its template keys.
- **GOV-R10** `[DESIGN]` `faculty_council` cannot be switched off; a `department_council` is created, suspended and archived with its department. `[DEFAULT]` Switching off a standing committee requires confirming a warning citing Reg. art. 27.
- **GOV-R11** `[DESIGN]` Units with history are archived, never deleted.
- **GOV-R12** `[DESIGN]` A custom Unit receives the standard skeleton with no specific modules, an empty Regulation & Guide page and the Request Engine's generic request and complaint types; its head then adds the Unit's own services with the request-type builder and writes its regulation, so a brand-new department works without code.
- **GOV-R13** `[DESIGN]` `restricted` Units show their people and cases only to their members, the Supervising Position of their lane and the Dean, whatever a Delegation's scope. This Unit flag is separate from the Request Engine's per-record sensitivity levels (`open` | `restricted` | `vault`): records of a `restricted` Unit default to at least `restricted`, and `vault` records still open only to their access list (REQ-R31).
- **GOV-R14** `[DESIGN]` A merged Unit offers the services of all its template keys; a service whose template no active Unit hosts is hidden from applicants, unless its request type names a fallback Unit (e.g., the legal types fall back to the default intake unit).
- **GOV-R15** `[DESIGN]` A Unit with open requests or active children is suspended only after the admin chooses "transfer to Unit X" or "suspend children too"; transferred requests get a timeline entry.

**Delegation and work distribution**
- **GOV-R16** `[DESIGN]` Law 49/1972 provides only for delegation by councils (art. 14) and Law 42/1967 art. 3 addresses ministers, so Delegation is a product authorization feature following administrative-law doctrine: written, specific, time-limited, never presumed. The printed decision's legal-basis line is editable and blank by default.
- **GOV-R17** `[DESIGN]` Every Delegation names scope, bundles and an end date. `[DEFAULT]` Suggested end: end of the academic year; maximum 12 months; renewal is a new decision.
- **GOV-R18** `[DESIGN]` No sub-delegation: `delegation.grant` is never delegable, and a delegator grants only bundles held by Position.
- **GOV-R19** `[DEFAULT]` Never delegable: assigning the Dean, Vice Dean and Faculty Secretary Positions, chairing a council, signing minutes as chair, voting, archiving the Organization. A Delegation never carries a financial or contracting approval by itself: such an approval also needs a valid AuthorityLimit (FIN-R7) and, for contracting, a matrix rule marked delegable (PRW-R6).
- **GOV-R20** `[DESIGN]` A Delegation expires at its end date, is revocable at once with a reason, and becomes `suspended` when the delegator's assignment ends; the successor may reactivate it, otherwise it is revoked after 14 days `[DEFAULT]`.
- **GOV-R21** `[DESIGN]` `founding_admin` ends once the Organization is `active` and a Dean or Vice Dean is assigned; further setup rights require a Delegation.
- **GOV-R22** `[DESIGN]` Every action under a Delegation or acting period stores on-behalf-of and prints "عن [المنصب] — بالتفويض رقم …" or "قائم بعمل …".
- **GOV-R23** `[DESIGN]` Without a HandlerMatrix row, all requests and complaints reach the head; the head always keeps every capability.
- **GOV-R24** `[DESIGN]` A multi-instance template may be instantiated any number of times, each instance with its own name, head and members; each Control instance is bound to a level, programme or department.

**Councils**
- **GOV-R25** `[LAW]` Faculty Council seats (art. 40): Dean as chair; the Vice Deans; department heads; one professor per department rotating yearly by seniority; one assistant professor and one lecturer (two each above ten departments) rotating yearly; at most three outside experts for two years; at most five additional professors for one renewable year by University Council decision. `[DEFAULT]` The third Vice Dean's seat is on.
- **GOV-R26** `[LAW]` Department Council seats (art. 52): all professors and assistant professors plus at most five lecturers rotating yearly by seniority; teachers of its courses may be invited without a vote (art. 54).
- **GOV-R27** `[LAW]` Items on appointing professors are attended by professors only; on appointing assistant professors, by professors and assistant professors (arts. 40, 53). `[DEFAULT]` Quorum and votes for such items count eligible members only.
- **GOV-R28** `[LAW]` Councils meet at least monthly on the chair's call, and when a majority of members requests it in a reasoned letter (Reg. art. 45). The system alerts the chair when a calendar month has no session.
- **GOV-R29** `[LAW]` A session is valid only with an absolute majority of all members present; decisions pass by majority of the votes of those present; on a tie the chair's side prevails (Reg. art. 46). `[DEFAULT]` Abstentions are recorded and counted for neither side.
- **GOV-R30** `[LAW]` Each council chooses a secretary yearly from its members; minutes are entered in a register signed by chair and secretary (Reg. art. 47).
- **GOV-R31** `[LAW]` The chair sets the agenda; a matter a member requests in writing during a session goes to the next session, which decides whether to consider it (Reg. art. 48).
- **GOV-R32** `[LAW]` Faculty Council minutes and decisions go to the University President within eight days (Law art. 42; Reg. art. 26); Department Council minutes and decisions go to the Dean within three days (Reg. art. 39). The system raises a task at signing and an overdue alert.
- **GOV-R33** `[LAW]` A council may delegate some competences to its chair or members (art. 14) and form permanent or temporary committees from members or other staff and specialists (art. 15; Reg. arts. 27, 49); each is recorded as a CouncilDecision. `[DEFAULT]` The concerned Vice Dean chairs each standing committee.
- **GOV-R34** `[LAW]` The Student Disciplinary Board is the Dean as chair, the concerned Vice Dean and the most senior of the Faculty Council's members (art. 183).
- **GOV-R35** `[DESIGN]` A session cannot enter `in_session` without quorum; minutes cannot be signed until every accepted item has an outcome; signed minutes and their decisions are immutable, and a correction is a new item in a later session.
- **GOV-R36** `[DEFAULT]` Item 1 of every ordinary session is "التصديق على محضر الجلسة السابقة"; session numbers restart each academic year ("الجلسة رقم (N) للعام الجامعي YYYY/YYYY"); invitations go out three days before.
- **GOV-R37** `[DESIGN]` `deferred` re-creates the item as `proposed` in the next session; `referred_to_committee` creates an item in that committee's inbox; `raised_to_higher_council` creates one in the parent council's inbox or, from the Faculty Council, a tracked external referral whose result is entered manually.
- **GOV-R38** `[DESIGN]` A decision on a referred request writes its number, session number, date and text to the request timeline and returns the request to the referring Unit.
- **GOV-R39** `[DESIGN]` A member declaring a conflict of interest on an item is excluded from its count and vote.
- **GOV-R40** `[DESIGN]` A temporary committee requires an end date, alerts its chair and the parent council's chair when it passes, and archives once its final recommendation is decided.
- **GOV-R41** `[DEFAULT]` Each council's Regulation & Guide page is seeded with its statutory competences (art. 41; art. 55; Reg. arts. 28–32 bis) as editable text, used as the "اختصاص المجلس" pick-list on referrals.

### 8. Integrations and notifications
- **In.** Rank, date of rank and department from Person 360 and `faculty_affairs` feed seat eligibility and rotation. The Unified Request Engine sends a CouncilMemo for each Referral to a council; it becomes a `proposed` AgendaItem. Unit memos enter the same inbox.
- **Out.** The Unit tree, lanes, heads, memberships, the HandlerMatrix, Delegations and acting periods are the authorization source for every module. CouncilDecisions go to request timelines and to executing Units' task lists. Positions, memberships, delegations given and received, council seats and attendance appear in Person 360.
- **External bodies.** A seeded, editable list (رئيس الجامعة، مجلس الجامعة، مجلس شؤون التعليم والطلاب، مجلس الدراسات العليا والبحوث، مجلس خدمة المجتمع وتنمية البيئة) supplies higher-body targets.
- **Notifications.** Head assigned or ended; absence started (to the substitute); Delegation granted, seven days before expiry, expired, revoked, suspended; session invitation with agenda; quorum at risk when apologies would break it; minutes ready to sign; notification deadline due and overdue; decision assigned and overdue; rotation due at academic-year start.

### 9. Reports, KPIs and printable documents
- **KPIs.** Vacant heads; active Delegations and those expiring within seven days; sessions held versus months elapsed; attendance rate per member; minutes notified on time; decisions executed on time; average days from referral to decision.
- **Documents.** الهيكل التنظيمي المعتمد؛ بطاقة وصف الوحدة؛ قرار تكليف / قرار تكليف بالقيام بالعمل؛ قرار تفويض؛ سجل التفويضات؛ بيان توزيع الاختصاصات داخل الوحدة؛ قرار تشكيل مجلس / لجنة؛ دعوة لحضور جلسة؛ جدول أعمال الجلسة؛ كشف الحضور؛ محضر الجلسة؛ مستخرج قرار من محضر المجلس؛ خطاب إبلاغ محاضر وقرارات مجلس الكلية إلى رئيس الجامعة؛ خطاب إبلاغ محضر مجلس القسم إلى العميد؛ تقرير متابعة تنفيذ القرارات (ما تم بشأن قرارات الجلسات السابقة).

### 10. Edge cases and acceptance criteria
- **GOV-AC1** Given a `draft` Organization, when the founding admin finishes the wizard with defaults, then every `on`, `on★`, `locked` and `auto` template exists as an `active` Unit with the fixed skeleton, and the Faculty Council holds its ex-officio seats.
- **GOV-AC2** Given the wizard was left at step ④, when reopened, then it resumes at ④ with earlier answers intact.
- **GOV-AC3** Given an active Organization, when an admin adds academic department "قسم الأمن السيبراني", then its Department Council exists with the department head as chair.
- **GOV-AC4** Given the default title is changed to "رئيس القسم", then every department without an override shows it on screens and printouts.
- **GOV-AC5** Given `green_office` has three open requests, when an admin switches it off, then a receiving Unit is demanded; after choosing `community_service` the requests appear there with a timeline entry and the Unit is `suspended`; switching it on later restores its services, members and history.
- **GOV-AC6** Given the admin merges `scientific_research` and `cultural_relations` into `postgraduate_studies`, then one Unit offers all three templates' services and the two tiles show "مدمجة مع الدراسات العليا".
- **GOV-AC7** Given the Dean is marked absent 1–5 March, then the senior Vice Dean sees Dean-level actions labelled "قائم بعمل" only in that window, and AuditLog entries carry the acting period.
- **GOV-AC8** Given the Dean delegates "إدارة وحدة محددة" for `warehouses` until 30 June, then the delegate manages only that Unit under the UX chapter's Delegation band (string 31: "هذا الإجراء بالتفويض عن عميد الكلية — …"), and on 1 July access is refused and the card shows "منتهٍ".
- **GOV-AC9** Given a delegate, when he opens the Delegations screen, then "تفويض جديد" is absent and a direct server call is refused.
- **GOV-AC10** Given the Dean's assignment ends, then his Delegations become `suspended` and the delegates and successor are notified.
- **GOV-AC11** Given a head ticks "يستقبل ويرد" for member A on "إفادة قيد" only, then A sees only those requests and cannot approve them.
- **GOV-AC12** Given a council of 20 members with 10 present, when the chair opens the session, then it is blocked; with 11 present it opens.
- **GOV-AC13** Given a vote of 6 for and 6 against with the chair for, then the outcome is `approved` and the minutes state that the chair's side prevailed.
- **GOV-AC14** Given an item on appointing a professor, then lecturers and assistant professors are marked "لا يحضر هذا الموضوع" and excluded from its count.
- **GOV-AC15** Given a request referred to the Faculty Council, when its decision is recorded and the minutes signed, then the applicant's timeline shows decision number, session number, date and text, and the referring Unit holds the request again.
- **GOV-AC16** Given Faculty Council minutes signed on day 0 and not notified, then a task exists from day 0 and an overdue alert appears on day 9; for a Department Council, on day 4.
- **GOV-AC17** Given the academic year starts, then the rotation assistant proposes the next professor per department by seniority, and seats change only after confirmation.
- **GOV-AC18** Given template `control`, when the admin creates "كنترول الفرقة الأولى" and "كنترول الفرقة الثانية", then two Units exist, each bound to its level with its own head and members.

### 11. Glossary
| Arabic | Key | Meaning |
|---|---|---|
| قطاع | `lane` | Units supervised by one leadership Position |
| عميد الكلية / وكيل الكلية | `dean` / `vice_dean` | Leadership Positions; organization admins |
| أمين الكلية | `faculty_secretary` | Top of the administrative staff, under the Dean |
| رئيس مجلس القسم | `department_head` | Head of an academic department (title configurable) |
| قائم بعمل | `acting` | Performing a post during absence or vacancy |
| تفويض | `delegation` | Scoped, time-boxed, revocable grant of authority |
| توزيع الاختصاص | `handler_matrix` | Who in the Unit handles which requests |
| وارد المجلس | `council_inbox` | Items awaiting scheduling |
| النصاب | `quorum` | Absolute majority of members |
| أمين المجلس / سكرتير المجلس | `council_secretary` / `council_clerk` | Member-secretary / clerical support |
| قرار / توصية | `council_decision` / `recommendation` | Council outcome / committee outcome |
| اللجان المنبثقة | `standing_committees` | Committees formed by the Faculty Council |

### 12. Assumptions to confirm with the faculty
1. The Law 42/1967 article reaching officials of undersecretary level (the Dean's powers over employees, Reg. art. 33) was not retrieved; confirm the legal-basis wording printed on a delegation decision.
2. Lanes of `medical_clinic`, `spaces_labs`, `planning_timetabling` and `council_secretariat`, and the chairs of the standing committees, follow practice, not text.
3. `on★` units (`examinations`, `medical_clinic`, `planning_timetabling`, `scientific_research`, `cultural_relations`, `green_office`) are pre-ticked on the owner's word; confirm each exists as a separate office.
4. Number and basis of Controls (per level, per programme, postgraduate) and whether they sit under `examinations`.
5. Whether the third Vice Dean sits on the Faculty Council; whether the five additional professors' seats are used.
6. How abstentions are counted; the quorum base for rank-restricted items.
7. Ratifying previous minutes, the notice period and session numbering are practice; decisions by circulation (بالتمرير) are not shipped.
8. Green Office and anti-violence units have no Supreme Council of Universities mandate: the Green Office is pre-ticked only on the owner's word and the anti-violence unit stays optional; the anti-violence and disability-support templates are faculty contact points for university-level bodies.
9. The Faculty Secretary is not an organization admin by default; Vice Deans' admin rights cover the whole Organization.
10. The owner described one Personnel Affairs office serving employees, assistant staff and faculty members; the catalog seeds `staff_affairs` and `faculty_affairs` as two Units sharing one module. Confirm whether the faculty wants one Unit (merge them in wizard step ④) or two.

---

## A2 — Unified Request & Complaint Engine, Correspondence & Archive, Legal Affairs, Quality Assurance, and Person 360 & Data Protection (محرك الطلبات والشكاوى — السكرتارية والأرشيف — الشؤون القانونية — ضمان الجودة — الملف الشامل وحماية البيانات)

### 1. Purpose and real-world context
Today a paper application reaches a unit window; the Dean or a Vice Dean writes a marginal endorsement (تأشيرة) such as "يُعرض على مجلس القسم"; the paper travels by hand and nobody, least of all the applicant, knows who holds it. Offices keep paper registers (سجل الوارد / سجل الصادر), re-ask for the same documents, gather accreditation evidence by hand and never record who read a file.

Legal basis: councils and their hierarchy (Law 49/1972 arts. 16, 40–42, 52, 55); grievances (تظلمات) decided within 60 days (Law 47/1972 art. 24); government complaints (PM Decree 1855/2017); legal departments (Law 47/1973 art. 1); e-signature (Law 15/2004 arts. 14, 18); personal data (Law 151/2020; executive regulation MCIT Decree 816/2025, issued 1 Nov 2025, transition year ended 1 Nov 2026); NAQAAE accreditation standards.

This chapter defines the backbone every Unit reuses: the Unified Request Engine and its extension points, Correspondence & Archive, Legal Affairs, the Quality Assurance and Measurement & Evaluation (M&E) units, Person 360 Profile and data protection. Unit-specific request types belong to their chapters; sessions and decisions to the Councils module.

### 2. Signature ideas
- **Parcel tracking (مسار الطلب)**: a vertical line of stations with the current one and expected date.
- **"عند مَن الآن؟" chip**: on every request: the single current holder, days held, due date.
- **Digital endorsement (تأشيرة)**: referral is one action — target, purpose, one line.
- **Recipe-card builder**: a request type is four questions: who may apply, what we ask, which documents, who handles it.
- **Document wallet (حافظة المستندات)**: upload once; verified documents are offered on later requests.
- **Auto-drafted council memo (مذكرة للعرض)**: built from the request; the decision flows back by itself.
- **Living guide (الدليل الحي)**: the Regulation & Guide lists services, documents and durations from published request types; the head writes only prose.
- **Data center**: People served (المستفيدون) → one click → Person 360; each person sees "من اطّلع على ملفي".

### 3. Roles and permissions
| Role | Can view | Can do | Delegable by Unit Head |
|---|---|---|---|
| Applicant (مقدم الطلب): undergraduate, postgraduate, teaching staff, assistant staff, employee, external/alumni, guest | Own requests, Person 360, access log | Draft, submit, reply, upload, cancel, rate, appeal | — |
| Handler (الموظف المختص): Unit Member ticked in the HandlerMatrix | Requests of ticked types; People served | Per tick: handle (يستقبل ويرد), decide (يعتمد), refer (يحيل), issue outputs (يُصدر); open requests on behalf | Granted by Head |
| Unit Head (رئيس الوحدة) | Whole unit, except `vault` records not listing him | Request types, HandlerMatrix, substitutes, reassignment, council memos, guide, holds, reopening | Request types, distribution, outputs, guide |
| Supervising Position (Vice Dean / Faculty Secretary / Dean) | Units under it | Escalations, vacant-head work, appeals | Via Delegation |
| Org Admin (Dean, Vice Deans, delegate) | All units; bottleneck map; `restricted` data, except inside Units flagged `restricted` (GOV-R13); `vault` only by break-glass | Org-wide types, override reassignment, suspend units | — |
| Appeal Reviewer (المختص بنظر التظلم) | The reopened request | Accept or uphold | — |
| Council Secretary (أمين المجلس) | Memos sent to his council | Acts in the Councils module | — |
| Registry Clerk (موظف السكرتارية) | Registers, archive | Register, number, circulate, file | Granted by Head |
| Legal Unit Member (عضو الشؤون القانونية) | Cases listing him | Sessions, memo | No |
| Quality / M&E Member | Standards, evidence, course files, surveys | Request, pin and approve evidence; audits | Granted by Head |
| Data Protection Officer, DPO (مسؤول حماية البيانات) | Logs, consents, breach register | Data-subject requests, breach procedure, retention | — |

Permission resolves: Position → Delegation → unit role → HandlerMatrix → sensitivity level.

### 4. Data entities and state machines
**4.1 Request-type definition (extension point for every chapter).** **RequestType**: Arabic name, key, owning Unit (resolved through its Unit Template key per GOV-R14; an optional fallback Unit serves the type when no active Unit hosts that template), category (`request` | `complaint` | `grievance` | `suggestion` | `inquiry` | `internal`), allowed applicant types, basis text (reused in service card and memo), sensitivity, version, status `draft → published → retired`, and switches `not_rejectable`, `requires_council_decision`, `fees_required`, `unit_initiated`, `module_created`, `anonymous_allowed`, `guest_allowed`. It owns:
- **FormField** (form schema): label, type (text, number, date, choice, person, course, file, table), required, show-if condition, locked prefill from Person 360, sensitivity.
- **RequiredDocument**: name, mandatory/conditional, wallet kind, "original must be sighted".
- **EligibilityRule**: a named module check (e.g., `is_enrolled`, `no_active_hold`) returning pass/fail and an Arabic message.
- **FeeHook**: Finance fee-item key, due `on_submission` | `before_delivery`, exemptions. **BudgetHook** (optional): amount and budget line for Financial Affairs' availability check. The engine never handles money; it waits for the signals paid/exempt and available/unavailable.
- **WorkflowStep**: order; kind (`review` | `approval` | `third_party_acceptance` | `clearance` | `council` | `external` | `fulfilment`); handler rule (unit role; Position holder; named person; or relation to the applicant: direct head, next head up, department head, academic advisor, course instructor, a colleague the applicant names); allowed actions, including return to previous step; `distinct_from` (steps needing different persons); duration; applicant-visible label.
- **SubStatus** (optional): key, Arabic label, parent status, pauses-SLA flag (e.g., "بانتظار قطعة غيار" under `under_review`); adds no transitions. Where another chapter gives a domain record its own state machine (e.g., NeedLine, Ticket, Booking, SpendFile, Advance, PromotionCase, RewardClaim, SolidarityApplication, TrainingPlacement), that machine describes the record only: the Request carrying it always uses the statuses of §4.2, and the record's current stage is shown on it as a SubStatus label.
- **CouncilPath** (ordered councils); **SLAPolicy** (working days, pause states, reminders, escalation chain); **OutputTemplate** (Arabic title, merge-field body, sign level, validity).

**4.2 Request.** Number `{UnitCode}-{YY}-{serial}` (never changed by referral), type version, applicant, origin (`applicant` | `on_behalf` | `unit_initiated` | `module` | `guest`), answers, documents, owning Unit, current step, **current holder**, holder-since, due date, status, sub-status, rating, links (referrals, memo, Decision, outputs, correspondence, parent request). **Holder** is exactly one of: the applicant (`draft`, `awaiting_payment`, `returned_to_applicant`); a unit queue or named person (`submitted`, `under_review`, `approved`); the referral target (`referred`); a council, through its secretary (`awaiting_council`); an external body, shown with the sending handler as follower (`with_external_body`); the Appeal Reviewer (`reopened`). **TimelineEvent** (append-only): actor, position, delegation, action, from/to holder, visibility (`applicant` | `internal`), text, attachments. **Appeal**: grounds, reviewer, outcome (`accepted` | `upheld`), reasons.

| # | From → To | Triggered by | Applicant sees |
|---|---|---|---|
| 1 | — → `draft` | Applicant, or Handler on behalf | "مسودة"; autosaved, deletable, no number |
| 2 | `draft` → `submitted` | Applicant, once eligibility, fields and documents pass; a unit or module for its own requests | "تم استلام طلبك", number, receipt, expected date |
| 3 | `draft` → `awaiting_payment` → `submitted` | System when a fee is due on submission; released by Finance signal | "بانتظار سداد الرسوم", number, payment reference |
| 4 | `submitted` → `under_review` | Handler or Head: "استلام" | "قيد المراجعة لدى {الوحدة}" |
| 5 | `submitted` / `under_review` → `referred` | Member with the refer tick, or Head: "إحالة" + purpose | "أُحيل طلبك إلى {الجهة} — {الغرض}" |
| 6 | `referred` → `under_review` | Target receives (becomes owner if for action), answers, or declines with reason; sender recalls; system returns it if the target is unavailable | "قيد المراجعة لدى {الوحدة الحالية}" |
| 7 | `under_review` → `returned_to_applicant` | Handler: "طلب استيفاء", itemised | "مطلوب منك استيفاء: …", deadline |
| 8 | `returned_to_applicant` → `under_review` | Applicant: "إرسال الاستيفاء"; same holder | "قيد المراجعة" |
| 9 | `returned_to_applicant` → `expired` | System after the silence period | "أُغلق لعدم الاستيفاء", reactivate button |
| 10 | `expired` → `under_review` | Applicant, once, within the reactivation window | "قيد المراجعة" |
| 11 | `under_review` → `awaiting_council` | Head approves the CouncilMemo | "معروض على {المجلس}", then "مُدرج بجلسة {التاريخ}" |
| 12 | `awaiting_council` → `under_review` | Councils module: Decision issued or item returned; sender recall before the agenda is published | "صدر قرار {المجلس}" with text; otherwise "قيد المراجعة" |
| 13 | `under_review` → `with_external_body` | Member with the refer tick, or Head: "مخاطبة جهة خارجية" | "لدى {الجهة} — الرد متوقع {التاريخ}" |
| 14 | `with_external_body` → `under_review` | Follower: "تسجيل الرد الوارد" with the returned decision or document | "ورد رد {الجهة}" |
| 15 | `under_review` → `approved` | Decider at the last approval step | "تمت الموافقة" |
| 16 | `under_review` → `rejected` | Same; reason mandatory | "تعذّر قبول الطلب — السبب: …", "تظلم" button |
| 17 | `approved` → `completed` | Fulfilment handler: "إتمام / تسليم"; automatic without a fulfilment step; a before-delivery fee inserts `awaiting_payment` | "المستند جاهز" or "اكتمل الطلب"; rating prompt |
| 18 | `submitted`, `awaiting_payment`, `under_review`, `returned_to_applicant`, `referred`, `awaiting_council`, `with_external_body` → `cancelled` | Applicant: "إلغاء الطلب" (at council only before the session starts) | "تم إلغاء الطلب" |
| 19 | `rejected` / `completed` → `reopened` | Applicant: "تظلم / إعادة فتح" with grounds; or Head: "إعادة فتح للتصويب" with reason | "تظلمك قيد النظر" |
| 20 | `reopened` → `under_review` | Appeal Reviewer: "قبول التظلم", naming a handler | "قُبل تظلمك وأُعيد الطلب للمراجعة" |
| 21 | `reopened` → previous `rejected` / `completed` | Appeal Reviewer: "تأييد القرار", reasoned, final | "رُفض التظلم — السبب: …" |

"Decider" = member with the decide tick. Three transitions written in the rules belong to this table: 12b `awaiting_council` → `with_external_body` when a Decision is raised to a body outside the faculty (REQ-R12; the sending handler becomes follower and REQ-R13 applies); 17b `approved` → `awaiting_payment` → `completed` for a before-delivery fee; 19b a Head's "إعادة فتح للتصويب" passes through `reopened` and transition 20 in one action, the Head naming the handler, and the applicant reads "أُعيد فتح طلبك للتصويب". Terminal: `completed`, `rejected`, `cancelled`, `expired`. Idle drafts are deleted after 30 days with notice.
Status chip labels (the short text on every chip; the table above gives the applicant's sentence): `draft` مسودة؛ `awaiting_payment` بانتظار السداد؛ `submitted` تم الاستلام؛ `under_review` قيد المراجعة؛ `returned_to_applicant` مطلوب استيفاء؛ `referred` محال؛ `awaiting_council` معروض على المجلس؛ `with_external_body` لدى جهة خارجية؛ `approved` تمت الموافقة؛ `rejected` مرفوض؛ `completed` مكتمل؛ `cancelled` ملغى؛ `expired` مغلق لعدم الاستيفاء؛ `reopened` تظلم قيد النظر.

**4.3 Referral.** Target, purpose, instruction, due date, reply, status `sent → received → answered`; `declined`, `recalled` and `auto_returned` are reachable from `sent` or `received`; `received` is final for action referrals. Purposes: `for_action` (للاختصاص) — the target becomes owning unit on receipt; `for_opinion` (لإبداء الرأي) — the holder moves and returns with the reply, ownership stays; `for_council` (للعرض على المجلس) — via CouncilMemo; `for_external` (مخاطبة جهة خارجية: university, ministry, Supreme Council of Universities) — carries outgoing Correspondence number, expected-return date and, later, the incoming reply; `for_information` (للعلم) — read-only copy, no holder change. **CouncilMemo**: request, council, drafted text (subject, applicant, facts, basis text, unit opinion, proposed decision, attachments), status `draft → approved_by_head → sent → on_agenda → decided`, or `sent → returned → draft`, or `sent` / `on_agenda` → `withdrawn` on recall or cancellation, which withdraws the AgendaItem; it references the Councils module's AgendaItem and CouncilDecision (called Decision in this chapter) and never copies them. **ClearanceLine** (إخلاء طرف): a `clearance` step fans out parallel lines, one per listed unit; each is `pending → cleared | has_dues` (with note), set by that unit or automatically from data (e.g., zero open custody); the owning unit stays holder.

**4.4 Work distribution.** **HandlerMatrix** (the only work-distribution entity; the Governance chapter's grid "من يستقبل ماذا" is its editor): member × request type, four ticks (handle, decide, refer, issue) equal to the Governance bundles `requests.handle`, `requests.decide`, `requests.refer`, `documents.sign`; a row may carry start and end dates. Assignment mode per type: `pick` (default), `manual`, `auto_balanced`. **Substitute**: member, deputy, from–to.

**4.5 Shared services (extension points).**
- **WalletDocument**: person, kind (org-wide list each chapter extends), file, number, issue/expiry dates, staff-verified flag, verifier, sensitivity, status `uploaded → verified | refused → expired | replaced`.
- **OfficialDocument**: serial, OutputTemplate, holder, issuing unit, approver, sign level (`system_approval` اعتماد إلكتروني | `wet_ink` توقيع وختم | `certified_e_signature`), unguessable QR token, copy counter, status `draft → issued → revoked | expired`. One public verification page serves all modules. Every printable that another chapter issues to a person or sends outside the faculty (statement, certificate, letter, card) is an OfficialDocument built from an OutputTemplate; no chapter keeps a private letter or certificate entity.
- **Hold (حجب خدمة)**: person, type (`financial` | `documents` | `disciplinary` | `advising` | `custody`), owning Unit, reason, applicant-visible message, blocked request-type keys or module actions, status `active → lifted`. Only the owning unit places and lifts it — its Head, a member holding the decide tick for the blocked types, or a module rule of that unit (e.g., FIN-R17); any request type or module checks it through `no_active_hold`.
- **Notification**: event key, recipient, channel, template, delivery status.
- **AuditLog** (actor, position, delegation, action, target, before→after, time, device) and **AccessLog** (who opened `restricted` or `vault` data, when, why). Modules write here; none keeps a private log.
- **Sensitivity level**, exactly three, on every field, section, document, request type and record: `open` (عام) — staff of units serving the person; `restricted` (مقيّد) — explicit permission, masked otherwise, every opening logged and shown to the person; `vault` (سري للغاية) — a per-record access list; nobody else, Org Admins included, sees content or existence. A field may be stricter than its section, never looser. "Explicit permission" for `restricted` data means, unless the owning chapter narrows it: the person; members of the owning Unit whose role or grid tick covers that record; Org Admins (outside Units flagged `restricted`); and anyone to whom the owning Unit Head grants time-boxed read access after a "طلب اطلاع", which is logged and visible to the person. A `vault` access list is seeded by the record kind in its owning chapter and changed only by the owning Unit Head; every change is written to the AuditLog and shown to the DPO.
- **ConsentRecord**: person, data use consented to, text version, given by (self | guardian), date, method, withdrawal date.
- **Anonymous intake** (`anonymous_allowed`): no identity is stored; a follow-up code (رمز المتابعة), shown once, is the only key for tracking and replies.
- **Guest intake** (`guest_allowed`): a signed-out page reached from a QR on a place or asset opens a short form with the target pre-filled and issues a follow-up code. External applicants (alumni, suppliers, public) register with national ID or commercial-register number and a one-time phone code, marked "غير موثّق" until staff sight the document.
- **SecureLink (رابط آمن لمرة واحدة)**: lets an external party view or upload one named item; single use, expiring, logged, revocable.

**4.6 Person 360, People served, Regulation & Guide.** A unit or module registers a **ProfileSection**: key, Arabic title, owning Unit, person types, sensitivity, fields, timeline event kinds. Core sections here: الهوية وبيانات الاتصال؛ الصفات والمناصب؛ الطلبات والشكاوى؛ المراسلات؛ حافظة المستندات؛ المستندات الصادرة؛ قرارات المجالس؛ التفويضات؛ الحجب؛ سجل الاطلاع. Other chapters contribute theirs. The person key is the national ID (passport for foreigners); a person may hold several affiliations. **People served** = persons matching the unit's population rule (e.g., "students of this department") plus anyone who ever filed a request to it. **RegulationPage** per Unit, fixed headings: ما نقوم به؛ خدماتنا (auto); ما نلتزم به (auto durations + prose); المطلوب منك (auto documents + prose); مواعيد العمل والتواصل؛ اللوائح المنظِّمة (attachments); status `draft → published`, version history.

**4.7 Correspondence & Archive.** **Correspondence**: direction, register, number `{serial}/{year}`, date, external reference, party, subject, classification, scan, linked request/case, file-plan code. Incoming: `registered → assigned → in_action → replied → filed` (or straight to `filed`). Outgoing: `draft → approved → numbered → dispatched → delivered | returned_undelivered`. **Circulation (تعميم)**: recipients, required action (للعلم | للتنفيذ | للرد), deadline, per-recipient `sent → seen → done`. **ArchiveFile**: file-plan code, contents, retention class, paper location, legal hold; `active → closed → due_for_review → extended | transferred | destroyed (minute no.)`.

**4.8 LegalCase** (`vault`): kind (`investigation` | `legal_opinion` | `lawsuit_followup` | `grievance_review`), number, referring authority, assignment document, persons concerned, sessions, result memo, authority's decision (حفظ | جزاء | إحالة للجامعة | إحالة للنيابة الإدارية); `registered → in_progress → memo_submitted → decided → closed`; `memo_submitted → in_progress` when returned.

**4.9 Quality.** **StandardSet → Standard → Indicator** (importable data); **EvidenceItem** (indicator, academic year, source `auto` | `upload` | `pinned`, snapshot, `missing → collected → approved → outdated`); **EvidenceRule** (data source → indicators); **CourseFile** per course offering (`not_started → spec_submitted → spec_approved → report_submitted → report_approved`; refusal steps back one state); **Survey**; **AuditVisit**; **ImprovementAction** (`open → in_progress → done → verified`, or back to `in_progress`).

**4.10 Data protection.** **DataSubjectRequest** (`received → in_progress → answered | refused`), **BreachRecord** (`detected → assessed → authority_notified → subjects_notified → closed`), **RetentionRule** per record kind.

### 5. Services and request types
All rows are [DEFAULT]; "all" = every applicant type; SLA in working days.

| Arabic name | Key | Who can apply | Required documents | Workflow steps and approvers | Referral targets | SLA |
|---|---|---|---|---|---|---|
| شكوى | `complaint_general` | all | optional evidence | Chosen unit (or default intake unit) → Unit Head replies → Supervising Position approves if against a person | any unit, Legal Affairs | 7 |
| طلب عام | `request_general` | all | optional attachments | Chosen unit (or default intake unit) → handler replies → Unit Head decides | any unit, a council | 7 |
| تظلم من قرار (for a decision not taken on a request; a decision on a request is contested with its own "تظلم" button, REQ-R22) | `grievance_decision` | all | copy of decision | Registry → reviewer other than decider → Dean | Legal Affairs, council | 15; cap 60 calendar days |
| طلب صورة طبق الأصل من مستند محفوظ | `archive_copy` | all | identity proof | Archive → Head approval → issue | — | 5 |
| طلب تصحيح بياناتي | `data_correction` | all | proof | Unit owning the section, through its own correction type where one exists (`student_data_correction`, `staff_data_update`, `asset_correction`) → DPO informed | — | 6 |
| طلب الاطلاع على بياناتي | `data_access` | all | — | DPO → export | — | 6 |
| طلب رأي قانوني | `legal_opinion` (internal) | Unit Heads, Dean | file | Dean endorsement → Legal Affairs → memo | — | 10 |
| إحالة للتحقيق | `investigation_referral` (internal) | Dean | incident memo, assignment | Legal Affairs registers case | University, Administrative Prosecution | per case |
| طلب استيفاء أدلة جودة | `evidence_request` (internal) | Quality Unit | — | Target Unit Head → upload | — | 10 |
| اعتماد توصيف/تقرير مقرر | `course_file_approval` (internal) | course coordinator | specification/report | Department Head (or the programme coordinator he names) → department council → Quality check | department council | 15 |
| مراجعة الورقة الامتحانية | `exam_paper_review` (internal) | course coordinator | paper, blueprint | M&E reviewer → feedback | — | 5 |
| طلب تحليل نتائج امتحان | `item_analysis` (internal) | coordinator, department head | — | M&E → report | department council | 10 |

Unit templates shipped here: السكرتارية والأرشيف (`secretariat_archive`, default intake unit), الشؤون القانونية (`legal_affairs`, optional), وحدة ضمان الجودة (`quality_assurance`), وحدة القياس والتقويم (`measurement_evaluation`).

### 6. Screens
1. **Services (الخدمات)**: tiles grouped by need, plain-word search; a tile opens the service card (who, documents, fee, duration, steps, "تقديم الطلب"). Empty: "لا توجد خدمات متاحة لصفتك حاليًا".
2. **Apply wizard**: one question group per step → documents (wallet first, camera upload) → review → confirmation with number. A failed eligibility check or hold shows its message and unit.
3. **My requests (طلباتي)**: cards with status and holder chips. Detail: "المطلوب منك الآن" box, مسار الطلب, conversation, actions (reply, add document, cancel, rate, appeal). Empty: "لم تُقدَّم أي طلبات حتى الآن".
4. **Unit inbox (الطلبات والشكاوى)**: four views only — جديد / عندي / لدى جهة أخرى / منتهٍ; «لدى جهة أخرى» carries the filter chips بانتظار مقدم الطلب، محال، لدى المجلس، لدى جهة خارجية, and «متأخر» is a filter chip on every view; one table (number, applicant, type, status, holder, age colour); search by number, name or national ID; bulk "استلام" and "توزيع"; "تسجيل طلب بالنيابة".
5. **Request workspace**: answers and documents (verify or refuse each) beside the timeline; two differently coloured composers, "رد لمقدم الطلب" and "ملاحظة داخلية"; sticky bar of allowed actions only: استلام، طلب استيفاء، اعتماد، رفض الطلب، إحالة إلى…، عرض على مجلس، مخاطبة جهة خارجية، إتمام; clearance lines as rows.
6. **Referral dialog**: إلى مَن, الغرض (radio choices with one-line explanations), التوجيه, due date; external bodies add outgoing number and expected-return date.
7. **Council memo editor**: pre-filled memo, editable blocks, attachment ticks, "اعتماد وإرسال للمجلس" (Head only).
8. **Request-type builder**: template gallery → four steps (who / questions / documents / path as step cards); collapsed advanced panel for everything else in §4.1; "معاينة بصفة مقدم الطلب" preview; publish.
9. **Work distribution (من يستقبل ماذا — the second view of the fixed tab «الأعضاء والصلاحيات», Governance screen 4)**: members × request types grid of four ticks; assignment mode; substitutes; warning when a published type has no decider.
10. **People served (المستفيدون)**: searchable list (name, ID, type, open requests, holds, last interaction); a row expands to the history with the unit and opens Person 360; "حجب خدمة" / "رفع الحجب". Empty: "لم تخدم الوحدة أحدًا بعد".
11. **Person 360**: folder cover (photo, name, affiliations, active holds), section tabs, one timeline filterable by unit. Restricted sections show a lock and "طلب اطلاع"; Org Admins and the DPO see "فتح اضطراري"; the person sees "من اطّلع على ملفي".
12. **Regulation & Guide (اللائحة والدليل)**: reading booklet; editors get a block editor for prose, preview and "نشر"; automatic blocks are locked. Empty: starter template.
13. **Bottleneck map (خريطة الاختناقات)**: units × age buckets (0–3, 4–7, 8–15, >15 days); a cell opens its list; "استعجال" nudges the holder.
14. **Correspondence (الصادر والوارد)**: tabs وارد / صادر / مذكرات داخلية / تعاميم; "تسجيل وارد" form with scan; letterhead composer; circulation tracker.
15. **Archive (الأرشيف)**: file-plan tree, retention badge, "مستحق المراجعة" list, destruction-minute wizard.
16. **Legal register (السجل القانوني)**: cases listing the user; sessions, memo, decision; "سري للغاية" watermark.
17. **Quality (الجودة)**: evidence shelf (standards → indicators, missing ones amber), course-file tracker, surveys, audits, improvement board.
18. **Public pages**: QR verification; guest form; tracking by follow-up code; SecureLink. **DPO console**: logs, consents, data-subject requests, breach countdown, retention.

Every error message states the next step.

### 7. Business rules
- **REQ-R1** [DESIGN] Every non-terminal request has exactly one current holder; no action may leave it empty. Staff see the holding person, unit and days held; the applicant sees only the unit, council or external body [DEFAULT].
- **REQ-R2** [DESIGN] The first action on a `submitted` request is "استلام" or referral for action with reason "ليس من اختصاصنا"; unreceived items alert the Unit Head after 2 working days [DEFAULT].
- **REQ-R3** [DESIGN] Reject, return, decline, uphold and every override require a reason; reject, return and uphold reasons are applicant-visible. Internal notes never reach the applicant on screen, in print, exports or notifications.
- **REQ-R4** [DESIGN] Applicant and unit may both add documents while the request is open; files are versioned, never overwritten.
- **REQ-R5** [DEFAULT] SLA counts working days (Sunday–Thursday minus holidays). The clock pauses, and resumes on exit, in `returned_to_applicant`, `awaiting_payment`, `awaiting_council`, `with_external_body` and any pausing sub-status. Reminders at 50% and 100%; escalation to Unit Head at 100%, Supervising Position at 150%. Total age is always shown.
- **REQ-R6** [DEFAULT] Silence period: 15 working days; reactivation once within 30 days.
- **REQ-R7** [DESIGN] A request has at most one open referral for action, opinion, council or external body; referrals for information are unlimited.
- **REQ-R8** [DEFAULT] Opinion referrals are due in 5 working days; overdue ones alert both heads and enable "استرداد". After receipt for action the new owner has 7 working days, or applies one of its own request types ("تطبيق مسار خدمة"), keeping number, answers and documents. A fourth action referral flags the request to the Supervising Position.
- **REQ-R9** [DESIGN] Unavailable holder: (a) member absent with Substitute → his open and new items go to the deputy; (b) no Substitute, or membership ended → unit queue, Head alerted; (c) Head absent → acting head; (d) Head position vacant → Supervising Position, labelled "لشغور المنصب"; (e) handler rule resolves to nobody → Unit Head, banner "لم يُحدَّد المسؤول".
- **REQ-R10** [DESIGN] A Unit holding or owning open requests cannot be suspended or archived unless the admin names a successor unit (default: parent) in the same step; owned requests and action referrals move to it, opinion referrals return as `auto_returned`, and its request types leave the catalog and referral pickers.
- **REQ-R11** [DESIGN] Council hand-off: approving a CouncilMemo creates one AgendaItem (source: Request Engine CouncilMemo) in the Councils module with memo, attachments and request link; the council becomes holder. The engine stores no session or decision data.
- **REQ-R12** [DESIGN] Returned events: item accepted → session date shown; item returned → back to sender with reason; Decision `approved` / `rejected` / `noted` → back to the sending handler with the excerpt (مستخرج قرار) attached and the outcome pre-selected for one-click execution — or, when the CouncilPath names a further council and the outcome is `approved`, with the next council's memo pre-drafted from it for the Head's one-click approval; `deferred` or `referred_to_committee` → stays `awaiting_council`; `raised_to_higher_council` → next council in CouncilPath, or `with_external_body` when outside the faculty (Law 49/1972 art. 16).
- **REQ-R13** [DESIGN] An external referral needs an outgoing Correspondence number and expected-return date; the follower is reminded on that date and every 7 working days after [DEFAULT], with a one-click follow-up letter (استعجال); the request leaves `with_external_body` only when the incoming reply and its document are recorded, or on cancellation.
- **REQ-R14** [DESIGN] Members act only on ticked request types; direct links to others are denied and logged.
- **REQ-R15** [DESIGN] Steps linked by `distinct_from` are never performed by one person, even under Delegation or Substitute (e.g., reviewer ≠ enterer); if nobody eligible remains, REQ-R9(e) applies.
- **REQ-R16** [DESIGN] In a `third_party_acceptance` step the named colleague holds the request and must accept; refusal, or 3 working days' silence [DEFAULT], returns it to the applicant to name another.
- **REQ-R17** [DESIGN] A `clearance` step completes when every line is `cleared`; a `has_dues` line tells the applicant which unit to settle with; automatic lines re-evaluate when their data changes.
- **REQ-R18** [DESIGN] Switches: `not_rejectable` removes the reject action (complete or return only); `requires_council_decision` blocks approval and rejection without a linked Decision; `fees_required` blocks progress until paid/exempt; `unit_initiated` lets a ticked member open a request about a person with a logged reason, the person being notified; `module_created` lets a module open a request from one of its events, logged with that event.
- **REQ-R19** [DESIGN] A request-type key is unique platform-wide and owned by exactly one Unit Template (for a multi-instance template such as the academic department or the Control, every instance hosts the type, and a request goes to the instance matching the applicant's or the course's department, level or programme; the staff types served by both `staff_affairs` and `faculty_affairs` go to whichever holds the applicant's StaffRecord); other units reference it and never copy it (e.g., `exam_excuse` — Student Affairs; `exam_accommodation` — disability support; `solidarity_aid` — Youth Welfare). Editing a published type creates a new version; running requests keep theirs.
- **REQ-R20** [DESIGN] Eligibility and holds are checked at draft start and on submission; only the Unit Head may override eligibility, with reason; only the owning unit lifts a hold. The applicant sees the hold's unit and message; a disciplinary hold shows only "برجاء مراجعة {الوحدة}".
- **REQ-R21** [DEFAULT] Cancellation after payment raises a refund flag to Finance; nothing is refunded automatically. With a BudgetHook, approval waits for Financial Affairs' availability signal.
- **REQ-R22** [DEFAULT] Appeal window: 60 calendar days after the decision notice, once per request, unless the owning chapter sets a shorter window or its own appeal type (`result_grievance`, `advisor_decision_appeal`, `solidarity_appeal`, `training_appeal`, `entitlement_grievance`, `appraisal_grievance`, `election_objection`), in which case the "تظلم" button opens that type and follows its route. Reviewer, never the decider: Unit Head if a member decided; Supervising Position if the head decided; Dean if a Vice Dean decided; for Dean or council decisions, the Dean after a mandatory Legal Affairs opinion, the reply stating the right to grieve to the University President.
- **REQ-R23** [LAW] A grievance against an administrative decision must be decided within 60 days of filing and a rejection must be reasoned (Law 47/1972 art. 24): grievances and reopened requests carry a hard due date of filing + 60 calendar days. [DEFAULT] Day 45 alerts the Dean.
- **REQ-R24** [DESIGN] A complaint closes only with an applicant-visible final reply and never restricts the complainant's other services (mirrors PM Decree 1855/2017). A person complained about never handles it or sees the complainant's identity; it goes to his superior.
- **REQ-R25** [DESIGN] Anonymous requests store no identity; a lost follow-up code cannot be recovered. Guest submissions are limited to 3 per device and 10 per QR per hour [DEFAULT]. A SecureLink dies after one use or 7 days [DEFAULT].
- **REQ-R26** [DESIGN] In-system approvals are labelled "اعتماد إلكتروني", never "توقيع إلكتروني"; "توقيع إلكتروني معتمد" is reserved for certificate-based signatures meeting Law 15/2004 art. 18. [DEFAULT] Documents leaving the faculty are printed, wet-signed and stamped; the scan is stored against the outgoing number.
- **REQ-R27** [DESIGN] Every OfficialDocument carries a serial and QR; reprints keep the serial and raise the copy counter; revocation needs a reason. The verification page shows only document type, serial, issuing unit, issue date, holder name and validity; a revoked document shows "مُلغى" with date and no personal data.
- **REQ-R28** [DEFAULT] Register numbers are sequential per register per calendar year, never reused; a cancelled number stays visible as "ملغى". Ordinary correspondence files are kept 10 years; destruction requires a recorded archives-committee minute and is impossible under legal hold.
- **REQ-R29** [LAW] No investigation of a teaching-staff member may be opened in the faculty; the only action is "رفع لرئيس الجامعة" (Law 49/1972 arts. 105, 112). [DEFAULT] The same block applies to assistant staff.
- **REQ-R30** [LAW] An employee investigation requires the attached assignment (تكليف) by the Dean or another competent official (Law 49/1972 arts. 162–163; Law 47/1973 art. 1).
- **REQ-R31** [DESIGN] A `vault` record opens only to its access list (legal cases: Legal Unit, Dean, named persons) and is absent from Person 360, search, reports and delegations for everyone else. Break-glass (فتح اضطراري), for Org Admins by Position (an acting holder counts during his acting period; a delegate never does) and the DPO only, and only where the record kind allows it (a kind may narrow it to the Dean or switch it off, as the student-life chapter does for clinic, disability and ConfidentialCase records), needs a typed reason, lasts 24 hours [DEFAULT], is logged, and at once notifies the owning Unit Head, the DPO and the access list.
- **REQ-R32** [LAW] Health, biometric, financial, religious, political and security data, and all data of minors, are sensitive and need explicit written consent, the guardian's for children, unless a legal provision applies (Law 151/2020 art. 1; Decree 816/2025): they are at least `restricted`; health, biometric, security, disciplinary and legal records are `vault` [DEFAULT]; capture stores a ConsentRecord or the legal basis; withdrawal raises a task to the owning unit.
- **REQ-R33** [LAW] Data-subject requests are answered within 6 working days; a BreachRecord starts a 72-hour countdown to notify the Personal Data Protection Centre, then 3 working days to notify the persons affected (Law 151/2020 arts. 7, 32; Decree 816/2025).
- **REQ-R34** [DESIGN] AuditLog and AccessLog are append-only for every role; exports and prints are themselves logged. SMS/WhatsApp carry only request number, plain status and a link [DEFAULT].
- **REQ-R35** [DESIGN] Survey results appear only in aggregate with at least 5 responses. [DEFAULT] A course offering is complete for the year only with an approved specification and report.
- **REQ-R36** [DESIGN] Evidence is a dated snapshot that later data changes never alter. A Quality Member can pin ("تثبيت كدليل") any completed request, report or OfficialDocument to an Indicator; a new standards edition never changes earlier years.
- **REQ-R37** [DESIGN] Regulation & Guide is edited only by Org Admin, Unit Head or a member the head delegates; each publication is versioned with editor and date. Person 360 shows every `open` and `restricted` section's title; content appears only within the viewer's permissions.

### 8. Integrations and notifications
- **Councils module**: receives AgendaItem creation and withdrawal; sends item accepted (session date), item returned, Decision issued (outcome, text, excerpt).
- **Finance**: receives fee reference, refund flag, amount and budget line; sends paid / exempt and available / unavailable.
- **Governance**: supplies Positions, reporting lines, absences, acting heads, Delegations, unit tree and status.
- **Owning modules**: supply EligibilityRules, ProfileSections, wallet kinds, OutputTemplates and notification templates; may place Holds and create requests.
- **Internal events** any module may subscribe to (payload: record id, type key, person, actor, time): `request.submitted`, `request.returned`, `request.referred`, `request.approved`, `request.rejected`, `request.completed`, `request.cancelled`, `request.reopened`, `council.decision_recorded`, `external.reply_recorded`, `clearance.line_set`, `document.issued`, `document.revoked`, `wallet.document_verified`, `hold.placed`, `hold.lifted`, `consent.withdrawn`, `vault.break_glass`.
- **Out**: every event to the Person 360 timeline; statistics, minutes, surveys, course files to EvidenceRules; outgoing letters to the register.
- **Channels**: in-app always; email default; SMS/WhatsApp optional. Staff receive one daily digest plus immediate overdue alerts.
- **Applicant notifications**: every transition in §4.2, in that table's wording; hold placed or lifted. **Staff**: new item, assigned, referral received / answered / overdue, memo returned, decision received, external reply due, clearance line waiting, SLA 50% / 100%, substitute activated, unit-suspension transfer.

### 9. Reports, KPIs and printable documents
KPIs: volume by type, unit and applicant type; median and 90th-percentile completion time; SLA compliance; return rate; referral hops; ageing by holder; council and external-body lead time; appeal rate; satisfaction; active holds by type; evidence completeness; course-file completion; data-subject requests on time.

Documents: إيصال استلام طلب؛ بيان حالة طلب؛ مذكرة للعرض على مجلس القسم / الكلية؛ رد على شكوى / تظلم؛ خطاب صادر؛ خطاب استعجال؛ مذكرة داخلية؛ تعميم؛ سجل الوارد / سجل الصادر؛ إخلاء طرف؛ محضر لجنة المحفوظات؛ مذكرة بالرأي القانوني؛ مذكرة بنتيجة التحقيق؛ توصيف مقرر؛ تقرير مقرر؛ تقرير البرنامج السنوي؛ التقرير السنوي لوحدة ضمان الجودة؛ خطة التحسين؛ تقرير المراجعة الداخلية؛ تقرير تحليل الورقة الامتحانية؛ إفادة بالبيانات الشخصية؛ ملخص الملف الشامل؛ دليل الوحدة.

### 10. Edge cases and acceptance criteria
- **REQ-AC1** Given any valid action sequence, when a request is non-terminal, then it has exactly one holder, named on the chip.
- **REQ-AC2** Given a verified, unexpired wallet document of the required kind, when applying, then it is pre-attached and replaceable.
- **REQ-AC3** Given 15 working days without reply to a return, then the request is `expired`; reactivated within 30 days it is `under_review`; a second reactivation is refused.
- **REQ-AC4** Given an opinion referral, when the target answers, then the sender holds it again and ownership never changed; given an action referral, when the target clicks "استلام", then the owning unit changes and the number does not.
- **REQ-AC5** Given an external referral lacking outgoing number or expected-return date, then sending is blocked; once sent the status is `with_external_body`, and only recording the incoming reply returns it to `under_review`.
- **REQ-AC6** Given a handler on leave with a Substitute, then the deputy holds his open and new items; given a vacant head position, when a step needs the head, then the Supervising Position receives it labelled "لشغور المنصب".
- **REQ-AC7** Given a unit with open requests, when suspended without a successor, then the action is blocked; with a successor, every request's timeline shows the transfer.
- **REQ-AC8** Given an approved CouncilMemo, then exactly one AgendaItem exists and the status is `awaiting_council`; given Decision `deferred`, it stays there; given `approved`, it returns to the sending handler with the excerpt attached.
- **REQ-AC9** Given a rejected request appealed within 60 days, then the reviewer is not the decider; when upheld, it is `rejected` again and a second appeal is refused.
- **REQ-AC10** Given a `not_rejectable` type, then no role is offered the reject action; given an anonymous request tracked by its follow-up code, then status and replies appear and the record holds no identity.
- **REQ-AC11** Given steps A and B linked by `distinct_from`, when the person who did A opens B, even as a delegate, then acting is refused.
- **REQ-AC12** Given a five-unit clearance step with an automatic custody line, when the person has zero open custody, then that line is `cleared` without human action, and the step completes only when all five are cleared.
- **REQ-AC13** Given an active financial hold blocking a request type, when the person applies, then submission is refused with the hold's unit and message; after the owning unit lifts it, submission succeeds.
- **REQ-AC14** Given a `vault` record, when an Org Admin outside its access list opens the profile, then the record is absent; after "فتح اضطراري" with a reason it opens, the owning Unit Head and DPO are notified, and the person sees the entry under "من اطّلع على ملفي".
- **REQ-AC15** Given a newly published request type, then its name, documents and duration appear in the unit's Regulation & Guide unedited; given a person who filed one request to a unit, then he is in its People served list and one click opens Person 360.

### 11. Glossary
| Arabic | Key | Meaning |
|---|---|---|
| عند مَن الآن؟ | `current_holder` | The single party holding the request |
| إحالة | `referral` | Sending a request to another unit, council or body |
| للاختصاص / لإبداء الرأي / للعلم | `for_action` / `for_opinion` / `for_information` | Transfer ownership / ask and return / copy only |
| لدى جهة خارجية | `with_external_body` | Waiting for an outside body's reply |
| تظلم | `grievance` / `appeal` | Formal objection to a decision |
| إخلاء طرف | `clearance` | Parallel sign-off by several units |
| حجب خدمة | `hold` | Block placed by a unit on a person's services |
| اعتماد إلكتروني | `system_approval` | Logged in-system approval, not a legal e-signature |
| سري للغاية | `vault` | Opened only by a per-record access list |
| رمز المتابعة | `follow_up_code` | Key for tracking an anonymous or guest request |

### 12. Assumptions to confirm with the faculty
1. The faculty is treated as subject to Law 151/2020, although its issuing law excludes data "processed in application of a legal provision"; the university's lawyers must confirm scope, where licence and registered DPO sit, and guardian consent for students under 18.
2. Retention periods come from a secondary study of the 1954 government archives regulation; confirm with the university archives committee.
3. Assistant-staff investigations are blocked by default: Law 49/1972 art. 154 puts their disciplinary board at university level, but the referring authority was not verified. Student-discipline rules are those of the Student Affairs chapter (STU-R21–STU-R23), not of this chapter.
4. Legal Affairs may exist only at university level; when its template is off, legal request types reach the default intake unit, which writes to the university.
5. Seeded standard sets: NAQAAE institutional guide, 3rd edition (July 2015), 12 standards, indicators per its amended list ("إصدار 2015 المعدل"); program accreditation "إصدار 2022 المعدل", 7 standards. NAQAAE is reported to have announced a 2026 edition (7 standards, 49 indicators) in November 2026 whose indicator texts and effective date were not yet published: load it as a new StandardSet when published, and confirm with NAQAAE which edition applies to the faculty's next visit.
6. Whether a council Decision returns when issued or only after the minutes are signed is a Councils-module setting (default: when the minutes are signed, as GOV-AC15 requires).
7. Every [DEFAULT] duration, window and rate limit needs confirmation; which records default to `vault` is a per-unit decision.
8. The verification page shows the holder's full name (masking is a per-template option); SMS and WhatsApp are optional and unverified for public bodies.

---

# PART B — Unit modules

## B1 — Personnel Affairs and Teaching-Staff Affairs (شؤون العاملين — شؤون أعضاء هيئة التدريس والهيئة المعاونة)

### 1. Purpose and real-world context
Two `service_department` Units share one module, **Staff Services (الخدمات الوظيفية)**: Personnel Affairs (إدارة شؤون العاملين, template `staff_affairs`) serves employees (موظفون) under the Civil Service Law 81/2016; Teaching-Staff Affairs (template `faculty_affairs`) serves faculty members (مدرس، أستاذ مساعد، أستاذ) and assistant staff (معيد، مدرس مساعد) under the Universities Law 49/1972. Assistant staff fall back on civil-service rules where Law 49 is silent (arts. 130, 157); universities apply the same fallback to faculty for leaves Law 49 does not regulate (Law 81, issuance art. 1). Missions and study leave follow Law 149/2020.

Today each person has a paper service file (ملف الخدمة); decisions are hand-copied onto a career form; a status statement (بيان حالة) is re-issued for every request; balances are hand-kept. The faculty rarely decides alone: the usual chain is department council → faculty council → university president, so files "disappear" at the university. Promotion research goes to the SCU permanent scientific committees (اللجان العلمية الدائمة) through an SCU electronic system, while the faculty-side path stays on paper. The university MIS HR system (نظام الفاروق) is a back-office tool; no staff self-service was found. Legal clocks (degree limits, renewals, absence) are tracked from memory.

Goal: any staff member obtains any staff service through a short wizard, sees where it stands, and finds every outcome in their Person 360.

### 2. Signature ideas
- **Career Road (مسيرتي الوظيفية)**: the UX chapter's Career ladder (السلم الوظيفي) — a rung per grade or rank, not a second metaphor — generated from the decision register; tapping a rung opens the scanned decision.
- **Promotion Readiness (مؤشر الجاهزية للترقية)**: a ring fed by the active ruleset that states the first eligible date and lists what is missing.
- **Leave cards (رصيد إجازاتي)**: one card per leave type with remaining days and a one-line rule; the wizard computes the return date and refuses in one plain sentence what the law refuses.
- **Statement on demand (بيان حالة فوري)**: status statement issued instantly from live data with QR; other request types fetch it instead of asking for an upload.
- **At-the-University board (ملفات لدى الجامعة)**: every file referred outside, with outgoing number, days elapsed and a "follow-up due" flag.
- **Deadline Radar (رادار المواعيد)**: one list of everything expiring within 90 days.
- **One-tap start and return (إقرار القيام / إقرار العودة)**: a single button on the day; silence starts the absence clock.
- **Substitute handshake (البديل)**: the nominated colleague accepts with one tap before the head sees the request.

### 3. Roles and permissions
|Role|Can view|Can do|Delegable by Unit Head|
|---|---|---|---|
|Staff member (self) — any Person with a non-ended StaffRecord|Own record, balances, Career Road, letters, requests|Apply, declare start/return, download own letters|—|
|Substitute (البديل; handled by the engine's `third_party_acceptance` step — «قائم بعمل» is reserved for acting on a Position)|The dates and applicant only|Accept or decline cover|—|
|Direct head (الرئيس المباشر) — Head of the person's Unit; for faculty and assistants the academic department head|Team calendar, team requests, attendance|First approval, confirm return, sign attendance sheet, write performance reports|To a deputy, time-boxed|
|Unit Member (الموظف المختص) of `staff_affairs` / `faculty_affairs`|Records of the staff categories and request types assigned|Check requests, maintain records, enter decisions, prepare letters; no final approval|Per request type|
|Unit Head|Whole unit|Assign types, sign unit outputs, record external decisions, adjust balances with reason, edit Regulation & Guide and Settings|"Sign outputs", "assign work"; not Settings|
|Org Admin (Dean / Vice Deans)|All `open` and `restricted` data; `vault` parts only per their access list|Final internal approval, sign referrals to the university|Via Delegation|
|Legal Affairs reader|Sanctions and investigations only|None here|—|
|Financial Affairs reader|Pay-affecting effects of approved decisions|Supply salary statements|—|

Medical reports and sanctions are `vault` records (REQ-R32) whose access list is the person, the Unit Head, the assigned Unit Member and the Dean (plus the Legal Affairs reader for sanctions); salary data is `restricted` and follows FIN-R26; every opening is written to the engine's AccessLog.

### 4. Data entities and state machines
Request lifecycle, Referral, council memos, the document wallet (حافظة المستندات) and correspondence numbering belong to the Unified Request Engine and sister modules; this chapter adds only these domain records.

- **StaffRecord (ملف الخدمة)** — one per Person; it is the career section of Person 360. Fields: `staff_category` (employee | assistant | faculty), `legal_regime` (civil_service | universities_assistant | universities_faculty), job title, functional group and level (employees), academic rank, Unit, national ID, insurance number, birth date, gender, disability flag, hire date, current-rank date, qualifications[]. Status: `probation` (تحت الاختبار) → `active` (على رأس العمل); `active` ⇄ `on_leave` (في إجازة) | `seconded` (معار) | `on_mission` (في مهمة علمية) | `suspended` (موقوف); `active → absent_unauthorised` (منقطع) `→ active | deemed_resigned` (مستقيل حكمًا); `deemed_resigned → active | ended`; `active → emeritus` (متفرغ) `→ ended`; any → `ended` (منتهي الخدمة, final). Person 360 shows the Career Road, leaves, promotion cases, letters and requests; health and disciplinary parts are `vault` (REQ-R32).
- **CareerDecision (قرار وظيفي)** — type (appointment, confirmation, promotion, transfer, assignment, secondment, leave, increment, sanction, emeritus, end), number, date, issuing authority, effective date, scan, persons[]. Append-only: `valid → superseded`.
- **LeaveType** (configuration) — key, Arabic name, regimes allowed, unit (day/month/year), entitlement rule, pay schedule, per-request maximum, career maximum, document required, substitute required, route, external step, counts toward ten-year cap, counts toward promotion interval, rejectable (yes/no).
- **LeaveBalance** — person, type, year, entitled, carried, used, pending.
- **LeaveRecord** — created when a leave request is approved; request link, dates, pay tier, abroad flag; for long absences also host, country, renewal number, cumulative years. `approved` (معتمدة) → `started` (قائم بالإجازة) → `returned` (عاد للعمل) → `closed` (مغلقة); `approved → cancelled` (ملغاة); `started → overstayed` (متأخر عن العودة) `→ returned | absence_case` (حالة انقطاع). Final: `closed`, `cancelled`, `absence_case`.
- **PromotionCase** — target rank, track (traditional | knowledge_economy), ruleset version, eligibility date, ResearchItem[] (each a link to one Publication of the research chapter — title, venue, year, authors and DOI are read from it, never retyped — plus file and similarity %), checklist, scores. `preparing` (تجهيز الملف) → `submitted` (مقدَّم) → `department_council` (مجلس القسم) → `at_scientific_committee` (لدى اللجنة العلمية) → `report_received` (ورد التقرير) → `department_council_2` → `faculty_council` (مجلس الكلية) → `university_council` (مجلس الجامعة) → `granted` (تمت الترقية) | `not_qualified` (لم يُرقَّ); `submitted`/`department_council → returned` (معاد للاستيفاء) `→ preparing`; any stage before `report_received` → `withdrawn` (مسحوب). Final: `granted`, `not_qualified`, `withdrawn`.
- **PromotionRuleset** (configuration, versioned per SCU cycle) — years in rank, early-submission months, minimum/maximum papers, minimum publication span, similarity ceiling, required courses, pass marks, tracks, checklist.
- **PerformanceReport** (employees) — year, two interim reviews, final grade, notification date. `draft → interim_1 → interim_2 → final_approved → notified → closed`; `notified → grievance_open → grievance_decided → closed`.
- **Sanction** — regime-specific type, days, decision, erasure due date. `recorded → erasure_due → erased`; non-erasable types stay `recorded`.
- **MonthlyAttendanceSheet** — Unit, month, exception days. `open → head_signed → unit_closed`; `head_signed → open` (reopen with reason).
- **Issued letters** — no private entity: every letter is the engine's OfficialDocument (OutputTemplate, serial, QR token, approver, sign level; `draft → issued → revoked | expired`).
- **Clearance (إخلاء طرف)** — no private entity: the `clearance` request type contains the engine's `clearance` WorkflowStep, which fans out one ClearanceLine per clearing Unit (`pending → cleared | has_dues`); when every line is `cleared` the request completes and the إخلاء طرف OfficialDocument is issued.
- **DeadlineItem** — person, kind, due date, source record; `upcoming → due → resolved | dismissed (with reason)`.

### 5. Services and request types
Applicants: E employee, A assistant staff, F faculty. Steps: H direct head; S substitute; DC department council; U owning unit check; D Dean (delegable); FC faculty council; X external referral to the university (decision recorded on return); PAY Financial Affairs. Where alternatives are separated by "/", the first applies to E, the second to A and F. SLA = faculty-internal working days, all `[DEFAULT]`. General complaints and grievances use the engine's cross-cutting types.

|Arabic name|Key|Who|Documents|Workflow|Referral targets|SLA|
|---|---|---|---|---|---|---|
|إجازة اعتيادية|`leave_annual`|E, A|—|S → H → U → D|—|2|
|إجازة عارضة|`leave_casual`|E, A, F|— (may be filed on return)|H → U|—|1|
|إجازة مرضية|`leave_sick`|all|medical report|U → X (medical council) / DC → FC → X|medical council, university|2|
|إجازة وضع|`leave_maternity`|all|birth certificate or due-date report|U → D|—|2|
|إجازة حج|`leave_hajj`|all|Hajj visa|H → U → D|—|3|
|إجازة أداء امتحان|`leave_exam`|E, A|exam timetable|H → U|—|2|
|إجازة رعاية طفل|`leave_childcare`|all|child's birth certificate, no-work declaration|H / DC → U → D → X|DC, university|10|
|إجازة مرافقة الزوج|`leave_spouse`|all|marriage certificate, spouse's contract or decision, passports|H / DC → U → D → X|DC, university|10|
|إجازة بدون مرتب|`leave_unpaid`|E, A|reason, evidence, no-work declaration|H / DC → U → D → X|DC, university|10|
|إجازة خاصة|`leave_special`|F|reasons, cover plan|DC → D → X|DC, university|5|
|إجازة دراسية / بعثة / منحة|`study_leave`|A, E|acceptance letter, funding proof, guarantor (if paid)|H → D → X / DC → FC → X|DC, FC, university|15|
|إعارة / تجديد إعارة|`secondment`|F, E|host contract, status statement (auto)|H → D → X / DC → FC → X|DC, FC, university|15|
|ندب|`assignment`|F, E|host request|H → D → X / DC → FC → X|DC, FC, university|10|
|نقل|`transfer`|all|consent of both sides|H → D → X / DC → FC → X|DC, FC, university|15|
|مهمة علمية|`scientific_mission`|F|invitation, plan|DC → FC → X|DC, FC, university|15|
|تفرغ علمي|`sabbatical`|F (أستاذ)|research plan, named substitute|DC → FC → X|DC, FC, university|15|
|ترخيص بعمل خارج الجامعة|`outside_work_permit`|F|description of the work|D → X|university|10|
|إقرار قيام / إقرار عودة|`leave_start`, `leave_return`|all|—|self → H confirms → U|—|1|
|إذن / مأمورية|`permission`, `errand`|E, A|—|H → U|—|1|
|تعيين مدرس مساعد / مدرس|`appointment_on_degree`|A|degree certificate, courses|DC → FC → X|DC, FC, university|15|
|ترقية علمية|`academic_promotion`|F (مدرس، أستاذ مساعد)|PromotionCase file|PromotionCase stages|DC, FC, university, SCU committee|per stage|
|تثبيت بعد فترة الاختبار|`probation_confirmation`|unit-initiated, E|probation report|H → U → D → X|university|10|
|ترقية وظيفية|`grade_promotion`|unit-initiated, E|last two reports (auto)|U → D → X|university|15|
|حافز التميز العلمي|`higher_qualification`|E|certificate|U → D → X|university|15|
|تظلم من تقرير الأداء|`appraisal_grievance`|E|statement|U → X (grievance committee)|university|15|
|بيان حالة وظيفية|`status_statement`|all|—|automatic issue|—|0|
|بيان مفردات مرتب|— (shortcut to Financial Affairs' `pay_statement`; no second type exists)|all|—|opens `pay_statement`|Financial Affairs|2|
|شهادة خبرة|`experience_certificate`|all|—|U → D signs|—|2|
|تحديث بيانات / إضافة مؤهل|`staff_data_update`|all|proof|U verifies|—|2|
|إقرار الذمة المالية|`financial_disclosure`|all|sealed envelope|U logs receipt → X|university|1|
|التأمين الصحي|`health_insurance`|all|photo, ID|U → X|health-insurance authority|5|
|استقالة|`resignation`|all|signed request|H → D → X / DC → FC → X|DC, FC, university|10|
|أستاذ متفرغ / طلب عدم الاستمرار|`emeritus`|unit-initiated; F to opt out|—|U → DC → FC → X|DC, FC, university|15|
|إحالة للمعاش|`retirement`|unit-initiated, all|insurance forms|U → X|insurance authority|20|
|إخلاء طرف|`clearance`|all|—|clearing Units in parallel → U|library, stores, Financial Affairs, IT|5|

### 6. Screens
1. **My Staff Services (خدماتي الوظيفية)** — top strip: rank or grade and status. Tile grid: رصيد إجازاتي، طلب جديد، طلباتي، مسيرتي الوظيفية، حافظة المستندات، خطاباتي، الجاهزية للترقية (faculty only). Empty: "لا توجد طلبات. يمكن البدء بطلب جديد".
2. **Leave wizard (طلب إجازة)** — three steps: type cards (balance + one-line rule; unavailable types greyed with the reason) → dates (holidays greyed, automatic day count and return date, "خارج البلاد" switch, substitute picker) → review and send. Errors are sentences: "رصيدك 4 أيام والمطلوب 6".
3. **Career Road** — past rungs below today, upcoming DeadlineItems as outlined rungs above it; filter by decision type; print.
4. **Promotion workspace (ملف الترقية)** — readiness ring, checklist, research table with an add-paper form, completeness bar, "تقديم لمجلس القسم", stage tracker showing external stages as "لدى اللجنة العلمية". Before eligibility the submit button is disabled and shows the date.
5. **Unit inbox** — the engine's inbox plus two saved views: "لدى الجامعة" (a filter of the engine's "لدى جهة خارجية") and "بانتظار العودة"; bulk assign.
6. **Staff registry (سجل الأعضاء والعاملين)** — searchable table; filters: category, Unit, status; a row opens Person 360.
7. **Leave ledger (سجل الإجازات)** — per person and type; manual adjustment requires a reason; year-end carry-over wizard listing proposed carry-overs for confirmation.
8. **Team calendar (تقويم الفريق)** — month grid; approved solid, pending striped; daily absent count; overlap warning.
9. **Attendance (كشف الحضور والانصراف الشهري)** — everyone present by default; the head marks exceptions only; approved leaves pre-filled; optional device-file import.
10. **Performance reports (تقارير الأداء)** — per employee: two interim notes, final grade, notify; shows the grievance countdown.
11. **At-the-University board** and **Deadline Radar** — card lists sorted by age or due date; actions: record follow-up, record returned decision, resolve.
12. **Decision register (سجل القرارات)** — add decision (type, number, date, scan); multi-select people for bulk decisions.
13. **Letter studio (إصدار الخطابات)** — pick template → preview → sign → serial and QR; the public verification page shows type, name, date, validity.
14. **Settings** — leave types, promotion ruleset, routes, letter templates, clearing Units, holidays, yearly increment rate, retirement-age table.

Every list has an empty state with one next action; every blocked action names the rule and, where one exists, the earliest allowed date.

### 7. Business rules
Bare article numbers in HR-R4…R11 refer to Law 81/2016; in HR-R16…R27 to Law 49/1972.

- **HR-R1** `[DESIGN]` Each StaffRecord has one `legal_regime`; rules evaluate against it, never against a Position held.
- **HR-R2** `[LAW]` Assistant staff follow civil-service rules where Law 49 has no specific text (Law 49 arts. 130, 157). `[DEFAULT]` Faculty use Law 81 arts. 48, 52, 53 for casual, Hajj, maternity and child-care leave.
- **HR-R3** `[LAW]` Annual leave (civil_service): 15 days in year one, usable after 6 months; 21 after one year; 30 after ten years; 45 from age 50 or with disability (Law 81 art. 49). `[DEFAULT]` Same scale for assistant staff; the leave year starts 1 January; the age-50 uplift applies from the next leave year.
- **HR-R4** `[LAW]` Casual leave ≤ 7 days a year, ≤ 2 days per occurrence (art. 48).
- **HR-R5** `[LAW]` Carry-over ≤ one third of entitlement for ≤ 3 years; unrequested leave lapses; leave requested and refused is flagged for cash compensation after 3 years (art. 50).
- **HR-R6** `[LAW]` Employee sick pay per 3 years: 3 months 100%, 3 months 75%, 6 months 50% (75% from age 50) (art. 51); the system records the tier decided by the medical council.
- **HR-R7** `[LAW]` Hajj leave 30 days once per career; maternity 4 months, at most three times (art. 52).
- **HR-R8** `[LAW]` Child-care leave ≤ 2 years per grant and ≤ 6 years per career; spouse leave must be granted when the spouse is abroad ≥ 6 months (art. 53).
- **HR-R9** `[LAW]` No transfer, assignment or secondment during the 6-month probation (art. 15); employee assignment ≤ 4 years (art. 33).
- **HR-R10** `[LAW]` Performance: at least two interim reviews before the final report; grades ممتاز، كفء، فوق المتوسط، متوسط، ضعيف; grievance within 15 days of notification, decided within 60 (arts. 25–26).
- **HR-R11** `[LAW]` Grade promotion requires كفء in the two preceding years (art. 29).
- **HR-R12** `[LAW]` Sanction types follow the regime (Law 81 art. 61; Law 49 art. 110). Employee erasure periods: 1 year (warning, deduction ≤ 5 days), 2 (5–15 days), 3 (15–30 days), 4 (others except dismissal and retirement) (art. 67). `[DESIGN]` Erased sanctions never print.
- **HR-R13** `[LAW]` Employee absent 15 consecutive days without permission: end-of-service case unless an excuse is accepted within the next 15 days (Law 81 art. 69(5); executive regulation art. 176). `[DEFAULT]` 30 non-consecutive days in a year raises a review flag only (art. 69(6) was ruled unconstitutional on 8 March 2025).
- **HR-R14** `[DEFAULT]` The periodic increment rate is a yearly setting (floor 7% on 1 July, Law 81 art. 37; 12% set for July 2026). Increments are recorded as bulk CareerDecisions.
- **HR-R15** `[LAW]` Faculty have no annual-leave balance; their annual leave is the vacation fixed by the university council (Law 49 art. 92).
- **HR-R16** `[LAW]` Faculty sick leave: up to 12 months at full pay per 3 years, extendable up to 12 months at 75% (art. 94).
- **HR-R17** `[LAW]` Faculty special leave ≤ 3 months, paid or unpaid (art. 93).
- **HR-R18** `[LAW]` Secondment term 2 years, renewable once (art. 85); none before 3 years of service (art. 90). `[DEFAULT]` Later renewals require the authority named on the returned decision.
- **HR-R19** `[LAW]` No new secondment, mission, sabbatical or spouse leave before a period equal to the previous one has elapsed (art. 90).
- **HR-R20** `[LAW]` Secondments + scientific missions + sabbaticals ≤ 10 years per career, unless a national-interest exception is recorded; spouse leave is not counted (art. 91).
- **HR-R21** `[LAW]` Scientific mission: 1 year, renewable once, report required on return (art. 87). Sabbatical: professors only, 1 year after each 6 years as professor, one professor per department per year (art. 88).
- **HR-R22** `[LAW]` Faculty spouse leave (≥ 1 year) must be granted (art. 89). `[DESIGN]` Non-rejectable types offer only "طلب استيفاء" at internal steps.
- **HR-R23** `[LAW]` Assistant staff cannot be seconded (art. 147).
- **HR-R24** `[LAW]` Degree clocks: معيد 5 years to the master's; مدرس مساعد 5 years to the doctorate (arts. 155, 156). `[DESIGN]` Radar items 12 and 6 months before.
- **HR-R25** `[LAW]` Promotion eligibility: 5 years as مدرس for أستاذ مساعد, 5 as أستاذ مساعد for أستاذ (arts. 69, 70); reapplication only one year after `not_qualified` and with new research (art. 75); the committee report is overdue after 2 months (art. 73).
- **HR-R26** `[LAW]` Faculty absent more than one month without permission become `absent_unauthorised`; no return within 6 months → `deemed_resigned` from the absence date; an accepted excuse makes the first 2 months paid and the rest unpaid leave (art. 117).
- **HR-R27** `[LAW]` Faculty retire at 60, staying to the end of the academic year (art. 113), then continue as مدرس / أستاذ مساعد / أستاذ متفرغ unless they opt out, without administrative posts (art. 121). `[DEFAULT]` Retirement age comes from a birth-date table (default 60).
- **HR-R28** `[LAW]` Financial disclosure is due within 2 months of appointment, every 5 years in January, and within 2 months of end of service (Law 62/1975 art. 3); only hand-in is logged.
- **HR-R29** `[LAW]` Study leave: age ≤ 50, semi-annual progress report, return service equal to the leave (Law 149/2020 arts. 15, 19, 24); the guarantor, the five-year cap and report follow-up are PGR-R14's, tracked on the MobilityCase.
- **HR-R30** `[DEFAULT]` Ruleset seed (15th SCU cycle 2025–2028): file accepted 3 months early; 5–8 papers; ≥ 24 months between oldest and newest; similarity ≤ 20% per paper; 3 training courses in 3 years; pass 60 (أستاذ مساعد) / 70 (أستاذ).
- **HR-R31** `[DEFAULT]` External referrals raise "follow-up due" every 15 working days (this chapter's override of the engine's 7-day default in REQ-R13).
- **HR-R32** `[DEFAULT]` A leave flagged abroad adds a university-approval step.
- **HR-R33** `[DESIGN]` Day-unit leaves exclude official holidays and weekly rest days; month- and year-unit leaves use calendar dates.
- **HR-R34** `[DESIGN]` Where a substitute is required, the request reaches the head only after acceptance; a substitute cannot have overlapping approved leave.
- **HR-R35** `[DESIGN]` Balance is reserved on submission, deducted on approval, restored on rejection, cancellation or early return.
- **HR-R36** `[DESIGN]` A LeaveRecord becomes `started` and `returned` only through the declarations; the head confirms the return.
- **HR-R37** `[DESIGN]` StaffRecord status changes only through a CareerDecision; an externally decided request cannot be approved without decision number, date and scan.
- **HR-R38** `[DESIGN]` Letters come only from templates with serial and QR; revoked letters verify as invalid.
- **HR-R39** `[DESIGN]` The system never computes pay.
- **HR-R40** `[DESIGN]` When the applicant is the direct head, step H moves to the next Head up the Unit tree.
- **HR-R41** `[DESIGN]` The absence counter runs from an `overstayed` LeaveRecord or from consecutive unexcused attendance days; at the regime threshold (HR-R13, HR-R26) the StaffRecord becomes `absent_unauthorised` and the LeaveRecord `absence_case`.

### 8. Integrations and notifications
- **Councils**: DC and FC steps become council memos; decisions return with session number and date.
- **Correspondence and archive**: each external referral takes an outgoing number; returned decisions are registered as incoming.
- **Legal Affairs**: investigation referral out; sanction decision in.
- **Financial Affairs**: unpaid leave, sick-pay tier, sanction deductions and increments out; `pay_statement` outputs in.
- **Timetable, advising, Control**: approved leave flags affected lectures and advisees and excludes the person from exam committees.
- **Postgraduate studies**: an awarded degree opens `appointment_on_degree` and resolves the degree clock.
- **Other Units**: any request type may attach a live status statement; clearing Units set their ClearanceLine (automatically where their data allows).
- **Naming**: where other chapters write "Staff Affairs" or "Personnel Affairs" they mean whichever of `staff_affairs` and `faculty_affairs` holds the person's StaffRecord.
- **Cultural Relations**: for `scientific_mission`, `study_leave`, `sabbatical` and `secondment` the council path passes through the `cultural_relations_committee` before the faculty council whenever that committee is active; approval creates the postgraduate chapter's MobilityCase, which returns travel dates and return reports. The ten-year and other career caps stay here.
- **Warehouses and Custody**: retirement, transfer, long-leave (over 30 days) and death events are sent as soon as they are decided, so the custody handover can start (PRW-R27); the Warehouses ClearanceLine returns `cleared | has_dues`.
- **Notifications** (in-app; email or SMS where configured): each step change; substitute request; start- and return-day prompts; DeadlineItems at 90/30/7 days to person and unit; follow-up due to the Unit Head; overstay to head and unit the next morning.

### 9. Reports, KPIs and printable documents
Reports: balances by Unit; absent today and this month; long absences with end dates; ten-year totals; staff by rank, grade, age; retirements over 5 years; promotion pipeline; degree clocks; attendance exceptions; turnaround by type; external-referral ageing.
KPIs: median days per request type; requests completed without a visit; overdue referrals; overdue DeadlineItems.
Documents: بيان حالة وظيفية؛ شهادة خبرة؛ طلب إجازة؛ إقرار قيام بالإجازة؛ إقرار عودة من الإجازة؛ إقرار عدم العمل خلال الإجازة؛ إخلاء طرف؛ مذكرة للعرض على مجلس القسم / مجلس الكلية؛ خطاب إحالة إلى الجامعة؛ إخطار انقطاع عن العمل؛ كشف الحضور والانصراف الشهري؛ تقرير تقويم الأداء؛ إخطار بتقرير الأداء؛ استمارة التقدم للترقية وقائمة الأبحاث؛ تقرير النشاط العلمي؛ سجل القرارات الوظيفية؛ إيصال استلام إقرار الذمة المالية.

### 10. Edge cases and acceptance criteria
- **HR-AC1** Given an employee with 5 months' service, when opening the wizard, then the annual-leave card is disabled naming the date it opens; at 8 months it shows 15 days.
- **HR-AC2** Given 6 casual days used, when 2 more are requested, then the request is blocked and 1 day is offered.
- **HR-AC3** Given a faculty member, when opening the wizard, then no annual-leave card exists.
- **HR-AC4** Given three maternity leaves recorded, when a fourth is requested, then it is blocked and child-care leave is offered.
- **HR-AC5** Given a مدرس with 2 years' service, when applying for secondment, then it is blocked citing art. 90 and the first allowed date.
- **HR-AC6** Given a معيد, when opening new requests, then secondment is not listed.
- **HR-AC7** Given a professor whose counted absences total 9 years, when requesting 2 more, then a warning shows the excess and the request proceeds only flagged "استثناء للمصلحة القومية".
- **HR-AC8** Given two sabbatical requests in one department for the same year, then the second cannot be approved while the first is open or approved: its approve action is disabled and names HR-R21.
- **HR-AC9** Given a complete spouse-leave request, then no reject action exists at any internal step.
- **HR-AC10** Given a leave that ended yesterday with no return declaration, then the record is `overstayed`, head and unit are notified, and an absence counter starts.
- **HR-AC11** Given an employee `overstayed` for 15 consecutive days, then an end-of-service case opens with a 15-day excuse countdown; an accepted excuse closes it and restores `active`.
- **HR-AC12** Given a faculty member `absent_unauthorised` who returns in month 4, when the return is recorded, then status returns to `active` and the excuse decision is requested.
- **HR-AC13** Given a referral sent 15 working days ago with no decision, then it shows "follow-up due" on the board.
- **HR-AC14** Given a request at step X, when the handler tries to approve without number, date and scan, then approval is refused.
- **HR-AC15** Given `not_qualified` dated D, then a new PromotionCase cannot be submitted before D + 1 year.
- **HR-AC16** Given a مدرس 4 years 9 months in rank under the seed ruleset, then the ring shows "يمكن التقديم" with the eligibility date; at 4 years 8 months submit is disabled.
- **HR-AC17** Given a faculty member turning 60 in March, then a retirement DeadlineItem is dated at the academic-year end and an `emeritus` case opens 90 days before.
- **HR-AC18** Given an erased sanction, when a status statement is issued in the variant that lists sanctions (for an entitled authority; the default statement lists none), then it does not appear.
- **HR-AC19** Given a QR of a revoked letter, when scanned, then the page states it is no longer valid.
- **HR-AC20** Given a department head applying for leave, then step H goes to the Dean.
- **HR-AC21** Given a decision entered with a wrong date, when corrected, then the original remains marked `superseded`.
- **HR-AC22** Given a Financial Affairs reader, when opening a StaffRecord, then medical reports and sanctions are hidden and the view is logged.

### 11. Glossary
|Arabic|Key|Meaning|
|---|---|---|
|ملف الخدمة|`staff_record`|Career-long personnel file|
|قرار وظيفي|`career_decision`|Decision changing career status|
|بيان حالة وظيفية|`status_statement`|Official summary of rank, dates, leaves|
|مفردات مرتب|`pay_statement`|Itemised pay statement, owned by Financial Affairs|
|إخلاء طرف|`clearance`|Proof of no dues or custody|
|إقرار قيام / عودة|`leave_start` / `leave_return`|Start-of-leave and return declarations|
|إعارة|`secondment`|Fixed-term work for another body|
|ندب|`assignment`|Temporary duty elsewhere, post retained|
|نقل|`transfer`|Permanent move|
|مهمة علمية|`scientific_mission`|Paid research visit|
|تفرغ علمي|`sabbatical`|Paid research year for professors|
|إجازة مرافقة الزوج|`leave_spouse`|Unpaid leave to join a spouse abroad|
|الهيئة المعاونة|`assistant_staff`|معيد and مدرس مساعد|
|اللجنة العلمية الدائمة|`scientific_committee`|SCU committee examining promotion research|
|أستاذ متفرغ|`emeritus`|Faculty member continuing after retirement age|
|تقرير تقويم الأداء|`performance_report`|Annual appraisal of employees|
|علاوة دورية / تشجيعية|`periodic_increment` / `merit_increment`|Yearly and merit pay rises|
|حافز التميز العلمي|`higher_qualification`|Incentive for a higher degree|
|جزاء / محو الجزاء|`sanction` / `erasure`|Disciplinary penalty and its lapse|
|انقطاع عن العمل|`unauthorised_absence`|Absence that may end service|
|إقرار الذمة المالية|`financial_disclosure`|Periodic assets declaration|

### 12. Assumptions to confirm with the faculty
1. The 15th-cycle promotion values in HR-R30 come from a secondary summary of the SCU rules approved 30 August 2025 (the official text is a scanned image); confirm each value, and how the knowledge-economy track (مسار اقتصاد المعرفة, Ministerial Decision 3197 of 14 December 2026) is applied.
2. Whether the university requires its own training-course count for promotion (Alexandria requires six).
3. Faculty casual, Hajj and maternity leave follow Law 81 by university practice; confirm the university's circular, and the annual-leave scale applied to assistant staff.
4. Who signs each leave (Dean or university president) under current delegation decisions; all routes ship as editable defaults.
5. Renewal authorities for secondment beyond the first renewal (university council, Prime Minister).
6. The retirement-age table: 60 today; Law 148/2019 art. 41 unifies it at 65 by 1 July 2040 through steps set by Prime-Minister decision.
7. Handling of 30 non-consecutive absence days after the 2025 constitutional ruling, pending new legislation.
8. Study-leave appraisal thresholds and maximum durations (executive regulation of Law 149/2020).
9. The university HR system in use (الفاروق or another) and whether import/export files are available; v1 assumes manual entry of returned decisions.
10. No amendment to Law 49/1972 after Law 1/2022 touching leaves, promotion or emeritus status was found (December 2026).
11. The clearing-Unit list and attendance device, if any.

---

## B2 — Financial Affairs (الشؤون المالية)

### 1. Purpose and real-world context
A faculty has no budget of its own: the university holds it (Law 49/1972, arts. 187–189) and notifies each faculty of its share (حصة الكلية). Money is classified under the Unified Public Finance Law 6/2022 (amended by Law 18/2024) and its Executive Regulation (Minister of Finance Decree 73/2024, "the Regulation"). Uses fall into eight chapters (أبواب); chapters 1–6 are the expenditures — the owner's "six chapters": 1 الأجور وتعويضات العاملين, 2 شراء السلع والخدمات, 3 الفوائد, 4 الدعم والمنح والمزايا الاجتماعية, 5 المصروفات الأخرى, 6 شراء الأصول غير المالية (الاستثمارات). Before any undertaking a commitment (ارتباط) must be certified; payment needs approval by the head of the entity or a written delegate, prior control by the Ministry of Finance (MoF) representatives (accounts manager, مدير الحسابات) and a two-signature electronic payment order. The books of record are GFMIS, the e-payment and e-collection system and the official ع.ح forms.

This module (Unit Template `financial_affairs`, kind `service_department`) is a tracking and advisory layer beside those systems. It never pays, posts entries or replaces GFMIS. It shows what was allocated, reserved, committed and spent per chapter, where every file stands, and what each person is owed or owes.

Pain points: nobody outside finance knows what is left in a line; memos bounce for "no appropriation"; files stall invisibly; advances age; entitlement sheets are rebuilt in spreadsheets; own-resource accounts live in private files; the Dean has no one-page picture.

### 2. Signature ideas
- **Budget jars (أبواب الموازنة):** six glass jars, each with four layers — spent (منصرف), committed (مرتبط), reserved (محجوز), available (متاح). Tapping a jar pours it into its items. No debit/credit vocabulary; at most four numbers per card.
- **Availability light (إشارة الإتاحة):** every money-bearing request in any Unit shows green/amber/red against its line before submission and reserves the amount on submit.
- **Disbursement journey (رحلة الصرف):** a parcel-tracking timeline per file: station, holder's name, days waiting.
- **Pre-submission checklist (قائمة ما قبل الإرسال):** every return is logged from a pick-list; the top reasons per expense type become the next requester's checklist.
- **Two numbers, five-minute reconciliation (المطابقة):** each record carries platform and official numbers; weekly, a clerk types the official balance per chapter and drift is flagged.
- **Entitlement cards (بطاقات الاستحقاق):** each reward is a card with its formula in one Arabic sentence, legal basis and cap; sheets are generated from other Units' data.
- **Advance hourglass (ساعة السلفة):** sand runs toward each advance's due date.
- **Dean's money page (صفحة العميد المالية) and wallets (المحافظ):** one page "where money came from → where it went"; one card per own-resource account.

### 3. Roles and permissions
"Head" is the Head of the Financial Affairs Unit. Desk roles are permission sets for Members; one Member may hold several, subject to FIN-R21.
When the optional templates `treasury` and `entitlements` are switched on, the collection desk (with `fee_refund`, `fee_statement`, `fee_relief`) and the entitlements desk (with `entitlement_claim`, `entitlement_grievance`, `pay_statement`) move to those Units (GOV-R14); otherwise they remain desks of `financial_affairs`.

| Role | Can view | Can do | Delegable by Head |
|---|---|---|---|
| Dean (العميد) | Everything; payroll rows only after an audited "open" | Approve files within his AuthorityLimit; forward reinforcement requests | Via Delegation |
| Vice Deans (الوكلاء) | Files, lines and wallets of their sector | Approve within a delegated AuthorityLimit | Via Delegation |
| Faculty Secretary (أمين الكلية) | Everything except payroll rows | Route files, chase stations | No |
| Head (مدير الشؤون المالية) | Everything in the Unit | Settings, lines, wallets, cards; assign handlers; FIN-R20 action; close years | Handler assignment only |
| Budget and commitment officer (مسؤول الموازنة والارتباط) | Lines, adjustments, all files | Enter share notices and adjustments; confirm or refuse commitments; reconcile | Reconciliation entry |
| Accounts officer (مسؤول الحسابات) | Files from `executing` onward | Prepare payment data; record form, order and signature references | Yes |
| Reviewer (مراجع مالي) | Files `in_review`, sheets | Pass or return; never edits amounts | Yes |
| Entitlements officer (مسؤول الاستحقاقات) | Cards, sheets, pay statements | Build and submit sheets; issue statements | Sheet preparation |
| Collection officer (مسؤول الخزينة والتحصيل) | Fee accounts, receipts, advances | Record payments, receipts, refunds, advance hand-over | Yes |
| MoF representative (ممثل وزارة المالية) — optional observer | Files at his station | Record pass, return or written refusal | No |
| Unit Head (any Unit) | Own Unit's files; lines chargeable by his Unit | Create spend and advance requests | To a Member |
| Person / student | Own entitlements, deductions, advances, fee account | Apply, pay, track | — |

### 4. Data entities and state machines
Every amount-bearing entity keeps official references; every change is written to the shared AuditLog of the Unified Request Engine chapter (no private log).

- **FiscalYear (السنة المالية):** label, start, end; `open (مفتوحة) ⇄ closing (قيد الإقفال) → closed (مقفلة)`.
- **FundingSource — "wallet" (محفظة):** kind `state_budget | special_fund | special_unit | paid_program | grant`; name; owner Unit; legal basis (text, reference, establishment date); share rules (party, %); Treasury-share % and exempt flag; account label; `draft → active ⇄ suspended`; `active | suspended → closed`.
- **ClassificationNode:** level `chapter | group | item | type`, code, Arabic name, parent, fiscal year.
- **BudgetLine (بند):** fiscal year, wallet, node, optional programme tag, control level `block | warn | track`, low-balance threshold, chargeable Units. Derived: `allocated` = sum of adjustments; `available = allocated − reserved − committed − spent`.
- **BudgetAdjustment (تعديل اعتماد):** line, kind `share_notice | reinforcement | transfer_in | transfer_out | reduction`, amount, decision reference, deciding authority, date. Immutable; corrected only by a reversing adjustment.
- **AuthorityLimit (حد الاعتماد المالي):** Position or Delegation holder, ceiling, chapters and wallets covered, delegating decision reference, validity dates.
- **SpendFile (ملف صرف):** origin request, requesting Unit, line, expense type, estimate, actual, payee, commitment, form and payment-order numbers, per-year amounts, attachments. States: `draft (مسودة) → reserved (محجوز) → committed (مرتبط) → approved (معتمد) → executing (قيد التنفيذ) → in_review (قيد المراجعة) → at_accounting_unit (بالوحدة الحسابية) → payment_ordered (صدر أمر الدفع) → paid (تم الصرف) → archived (محفوظ)`. Files with nothing to procure skip `executing`; `in_review` ends with the reviewer's pass plus the Authority's approval of the payment form. Side states: `returned (مُعاد)` from `reserved`, `in_review` or `at_accounting_unit` — resubmission re-enters the returning station; `refused (ممتنع عن صرفه)` from `at_accounting_unit` → `in_review`, `payment_ordered` or `cancelled` (FIN-R8); `cancelled (ملغى)` from any state before `payment_ordered`.
- **Advance (سلفة):** kind `permanent | temporary`, holder (Person), amount, purpose, line, due date, settlements. `requested (مطلوبة) → approved (معتمدة) → disbursed (مصروفة) → partially_settled (مسواة جزئيًا) → settled (مسواة)`; `disbursed → settled`; `disbursed | partially_settled → overdue (متأخرة) → partially_settled | settled`; `requested → rejected (مرفوضة)`; `requested | approved → cancelled`. A permanent imprest stays `disbursed`; each replenishment is a SpendFile; it is `settled` or re-confirmed at year close and on change of holder.
- **EntitlementRule — "card" (بطاقة استحقاق):** key, Arabic sentence, formula template (`units × rate`, `% of salary × days`, `hours over load × rank rate`, `tier table`, `equal split`), rates, caps, deductions, legal basis, approval reference, effective dates, line, data source, approver; `draft → active → retired`.
- **EntitlementSheet (كشف استحقاق):** card, period, source snapshot, rows (Person, basis, gross, deductions, net, exception flag). `draft → in_review → approved → sent_to_accounts → paid`; `in_review → returned → draft`. `sent_to_accounts` creates one SpendFile; `paid` mirrors it.
- **FeeSchedule:** programme, level, academic year, fee items and amounts, wallet.
- **StudentCharge (مطالبة):** `due (مستحقة) → partially_paid (مسددة جزئيًا) → paid (مسددة)`; `due | partially_paid → exempted (معفاة)`; `partially_paid | paid → refunded (مستردة)`; `due → cancelled`.
- **FeePayment:** charge, amount, channel, e-receipt reference, date. **InstallmentPlan:** instalments with due dates; `active → completed | defaulted`; `defaulted → active` on a new decision. **FeeRelief:** kind `instalment | partial | full | solidarity_offset`, amount, decision reference, source request. **FeeRefund:** `requested → approved → sent_to_accounts → paid`; `requested → rejected`.
- **RevenueReceipt (إيراد)** (called Receipt in this chapter; distinct from the Warehouses chapter's GoodsReceipt): wallet, amount, channel, external reference, generated share entries.
- **Reconciliation (محضر مطابقة):** date; per chapter official balance, platform balance, drift, note; `open → explained → closed`.

### 5. Services and request types
All run on the Unified Request Engine. "Authority" = the holder of a valid AuthorityLimit covering the file's chapter and wallet whose ceiling is the lowest that still covers the amount (ties: the more junior Position first); when none covers it, the file is routed to "university" (FIN-AC5).

| Arabic name | Key | Who can apply | Documents | Workflow and approvers | Referral targets | SLA |
|---|---|---|---|---|---|---|
| طلب صرف / شراء | `spend_request` | Unit Heads | مذكرة عرض, specification or quotation | availability light → commitment officer → Authority → Procurement | Procurement and Warehouses; university above ceiling | 3 days to commitment |
| إفادة بتوافر الاعتماد | `availability_statement` | Unit Heads, Procurement | — | commitment officer | — | 1 day |
| طلب سلفة مؤقتة | `temp_advance` | staff through their Unit Head | memo, purpose, estimate | availability → Head → Authority → collection officer marks disbursed | — | 2 days |
| تسوية سلفة | `advance_settlement` | advance holder | invoices, returned-cash receipt | accounts officer → reviewer | — | 3 days |
| استعاضة السلفة المستديمة | `imprest_replenish` | imprest holder | expense statement, receipts | accounts officer → reviewer → SpendFile | — | 5 days |
| طلب صرف مستحقات | `entitlement_claim` | teaching staff, assistant staff, employees | per card | entitlements officer → reviewer → card approver | Postgraduate Studies, Control, university | 10 days |
| تظلم من استحقاق مالي | `entitlement_grievance` | any payee | statement | entitlements officer → Head | Dean | 7 days |
| بيان مفردات مرتب | `pay_statement` | staff, employees | — | entitlements officer | Staff Affairs | 2 days |
| استعلام عن مستحقات | `payee_inquiry` | staff, external suppliers | file or invoice number | automatic from the journey; else accounts officer | — | instant / 2 days |
| استرداد رسوم | `fee_refund` | students, external | payment proof, bank details | collection officer → reviewer → Authority | university | 15 days |
| إفادة سداد الرسوم | `fee_statement` | students | — | automatic | — | instant |
| طلب تقسيط أو إعفاء من الرسوم / تنفيذ دعم التكافل | `fee_relief` | students (directly, or referred `for_action` by Student Affairs); opened by the system from an approved Youth Welfare `solidarity_aid` decision | proof of circumstances, or the `solidarity_aid` decision | collection officer → Head → Authority (both approvals skipped for a `solidarity_aid` decision or a seeded exemption) → collection officer applies FeeRelief | — | 2 days |
| الموقف المالي لإخلاء الطرف | `finance_clearance_step` (not a request type: the automatic ClearanceLine Financial Affairs contributes to Staff Affairs' `clearance` and Student Affairs' `student_clearance`) | — | — | automatic "cleared" if no dues or open advances; else lists them | — | instant |
| طلب تعزيز بند / مناقلة | `line_reinforcement` | Head; Unit Heads through the Head | justification | Dean → sent to university; outcome recorded as BudgetAdjustment | university | reminder every 14 days (overrides the engine default of REQ-R13) |
| شكوى مالية | — (the engine's `complaint_general` addressed to this Unit; no separate key) | anyone | — | Head | Dean | 7 days |

### 6. Screens
Every finance term has a one-line "ماذا يعني؟" explanation. Unless stated, an empty list shows one sentence on what to do first plus one button; a failed save keeps the typed data.

1. **Finance Overview (the fixed tab «نظرة عامة»; «الرئيسية» is only the role home):** eight tiles — الموازنة، رحلة الصرف، السلف، الاستحقاقات، الرسوم الدراسية، المحافظ، المطابقة، التقارير — each with one count. Empty: "يبدأ العمل بإدخال حصة الكلية للسنة المالية".
2. **Budget jars (أبواب الموازنة):** six jars (chapters 7–8 hidden unless enabled); wallet switch; year-end countdown strip. Tap → item table (allocated, committed, spent, available, mini-bar) → **line statement (كشف حساب البند)**, chronological, linking to files. Error: banner "آخر مطابقة منذ … يومًا" when reconciliation is stale.
3. **Spend request wizard (طلب صرف):** (1) what and why; (2) suggested line + availability light; (3) checklist and documents; (4) send. A red light shows the shortfall.
4. **Disbursement journey (رحلة الصرف):** stage board of at most five grouped columns (UX-R12), each with count and oldest age; the full station list is the table view. File page: timeline, documents, reference fields, one primary button for the next legal step, "إعادة مع ذكر السبب".
5. **Advances (السلف):** cards with hourglass; settlement wizard (invoices + cash returned must equal the advance; a mismatch shows the difference).
6. **Entitlements (الاستحقاقات):** card library; new-sheet wizard (card → period → pull data → exceptions → totals against availability → send). Empty card rate: "برجاء إدخال الفئة المعتمدة أولًا".
7. **Fees (الرسوم الدراسية):** schedule editor; student account (charges, payments, plan); daily collection match by channel; relief and refund queues.
8. **Wallets (المحافظ):** one card per wallet — income, spending, share pie, spendable balance.
9. **Dean's money page (صفحة العميد المالية):** flow diagram, three generated Arabic sentences, files awaiting his approval, five oldest stuck files, overdue advances, near-empty lines. Printable.
10. **Reconciliation (المطابقة):** one row per chapter; type the official figure; drift appears; note required if non-zero.
11. **My dues (مستحقاتي):** Person 360 financial tab — entitlements, deductions, advances, fee account.
12. **Settings (الإعدادات):** fiscal calendar, classification import, authority limits, stations, checklists, channels, deductions, return reasons, legal numbers with source and effective date; setup question "هل بالكلية وحدة حسابية؟" — if no, the last three stations read "بالجامعة".

### 7. Business rules
- **FIN-R1** `[LAW]` Uses fall into eight chapters; 1–6 are expenditures; each divides into groups, items and types (Law 6/2022 art. 12; Regulation arts. 15–16). The tree is imported data, versioned per fiscal year.
- **FIN-R2** `[LAW]` The fiscal year runs 1 July–30 June (Law 6/2022 art. 1 as amended by Law 18/2024).
- **FIN-R3** `[LAW]` No SpendFile moves from `reserved` to `committed`, and no Advance from `requested` to `approved`, without a commitment confirmation: officer, date, official commitment number and two ticked statements — "البند يسمح بالصرف" and "الاعتماد يكفي" (Law 6/2022 art. 35 as replaced by Law 18/2024; Regulation arts. 53–54, 60).
- **FIN-R4** `[LAW]` Multi-year and recurring contracts record an amount per fiscal year; each new year lists them as proposed start-of-year commitments for register 292 ع.ح (Regulation arts. 52, 55).
- **FIN-R5** `[LAW]` A chapter-6 file must carry its investment-plan project reference (Law 6/2022 art. 35 as replaced).
- **FIN-R6** `[LAW]` The platform never moves appropriations: a transfer between chapters needs a law; one within a chapter is decided outside the faculty (Law 6/2022 art. 36; Regulation arts. 56–57). Every change is a BudgetAdjustment with a mandatory decision reference.
- **FIN-R7** `[LAW]` A file reaches `payment_ordered` only with (a) approval of the payment form by a holder of a valid AuthorityLimit covering the amount who is not a Member of the accounting unit, and (b) the order number plus first-signature (entity head or delegate) and second-signature (accounts manager or deputy) marks (Law 6/2022 arts. 38, 40; Regulation arts. 64, 79). A paper order requires an exception reason (Regulation art. 65).
- **FIN-R8** `[LAW]` A refusal by the MoF representative requires written reasons. The only exits from `refused` are: corrected → `in_review`; a decision of the head of the entity recorded with name, date and reference → `payment_ordered`; or `cancelled` (Law 6/2022 art. 39).
- **FIN-R9** `[LAW]` A 15-day clock starts when a file with complete documents enters `at_accounting_unit` (Regulation art. 64): amber at day 10, red and escalated at day 15.
- **FIN-R10** `[LAW]` An overdue temporary advance shows the notice that late settlement bears a charge at the Central Bank rate (Law 6/2022 art. 44; Regulation art. 68). The system does not compute it.
- **FIN-R11** `[LAW]` A `special_fund` or `special_unit` wallet cannot become `active` without a legal-basis reference; if established after 9 February 2022 it requires a law reference (Law 6/2022 arts. 6–7; State Council General Assembly fatwa, February 2023).
- **FIN-R12** `[DEFAULT]` Checklists are seeded from Regulation Annex 3: استمارة 50 ع.ح (purchase memo, supply order, approved invoice, addition voucher, inspection report); استمارة 132 ع.ح (authority decision, payment memo, deductions statement).
- **FIN-R13** `[DEFAULT]` Supervision and examination cards are seeded from the Universities Law Executive Regulation arts. 293–295: supervisor EGP 400 (master's) / 1,000 (PhD) after the defence, capped at EGP 4,000 per academic year, co-supervisors split equally; examiner EGP 100 / 250. Cards for exam work, overload hours, quality and publication ship with empty rates.
- **FIN-R14** `[DEFAULT]` Control level `block` on chapters 2 and 6, `warn` elsewhere; low-balance alert at 15%; year-end countdown from 1 April.
- **FIN-R15** `[DEFAULT]` Temporary advance due in 30 days; one open temporary advance per holder; above EGP 16,000 an MoF authorisation reference is required. Imprest ceiling and per-payment limit are empty settings.
- **FIN-R16** `[DEFAULT]` Treasury share 15% of monthly own-resource revenue, due by day 21 of the following month; exempt-flagged wallets (grant-funded education and research projects) are skipped.
- **FIN-R17** `[DEFAULT]` An unpaid charge fails `finance_clearance_step`; blocking registration is a switch per programme, applied as an engine Hold of type `financial` that only Financial Affairs places and lifts; the cash channel is off. Seeded exemptions: children of martyrs and of those totally disabled in military or security operations 100%, partially disabled at least 50% (Supreme Council of Universities, 28 June 2025).
- **FIN-R18** `[DESIGN]` Submitting reserves the estimate; return or cancellation releases it; commitment replaces reservation; payment replaces commitment. No amount sits in two layers.
- **FIN-R19** `[DESIGN]` Actual above committed requires a top-up reservation and a new commitment confirmation.
- **FIN-R20** `[DESIGN]` On a `block` line a shortfall stops submission. Only the Head may "proceed on official balance" (الاستناد إلى الرصيد الرسمي) by typing the official available figure; this opens a Reconciliation and appears on the Dean's page.
- **FIN-R21** `[DESIGN]` Preparer, reviewer and approver of one record are three different people (supports Regulation art. 73).
- **FIN-R22** `[DESIGN]` Every amount-bearing record shows "للمتابعة فقط — المرجع الرسمي GFMIS" and cannot reach `paid` without an official reference.
- **FIN-R23** `[DESIGN]` Wallet shares total 100%; each Receipt generates one entry per share; only the faculty share is spendable.
- **FIN-R24** `[DESIGN]` A card cannot be `active` without legal basis and approval reference (supports Law 6/2022 art. 74). A Person appears once per basis per sheet; caps are enforced across sheets.
- **FIN-R25** `[DESIGN]` Closed years are read-only. Rollover copies lines with zero amounts and carries open commitments, advances and unpaid charges, never unspent balances.
- **FIN-R26** `[DESIGN]` Payroll rows are visible only to the payee, entitlements officers, the Head and the Dean; every view is audited.

### 8. Integrations and notifications
- **In:** Procurement and Warehouses (order, invoice, inspection and addition references; drives `executing`); Staff Affairs (rank, grade and pay-affecting decisions — unpaid leave, sick-pay tier, sanction deductions, increments; it holds no salary figure, HR-R39); Control (committee and invigilation days); Timetable (hours against load); Postgraduate Studies (defences, supervisors, examiners); Quality and research Units (eligible tasks, publications); Student Affairs (enrolment, fee-assessment triggers; fee-relief requests it refers `for_action` to `fee_relief`); Youth Welfare (`solidarity_aid` decisions, activity advances).
- **Out:** availability light to every Unit's request forms; reservation and commitment status to Procurement; fee status and holds to Student Affairs; `finance_clearance_step` answers; financial tab to Person 360.
- **Unified Request Engine:** a FeeHook's fee-item key resolves to a FeeSchedule fee item and raises a charge; a FeePayment or FeeRelief answers the engine with `paid` or `exempt`. A BudgetHook is answered by the availability light as `available` or `unavailable` and reserves the amount (FIN-R18). A refund flag from a cancelled paid request (REQ-R21) opens `fee_refund`. Youth Welfare's union fee (SLC-R6) is a fee item whose receipts enter a `special_fund` wallet carrying the 70/30 share rule; ActivityBudget reads that wallet.
- **Import/export:** spreadsheet import of classification and share notices; export of sheets and file data in the order staff retype into GFMIS. No direct connection to GFMIS or e-collection in version 1.
- **Notifications:** file past station SLA (holder, then Head); 15-day clock (Head, Dean); line below threshold (Head, chargeable Unit Heads); advance due in 7 days and overdue (holder, Head); sheet approved and paid (payees); fee due and paid (student); reconciliation drift (Head); awaiting approval (Authority); monthly and year-end surprise cash count (Head; Regulation art. 75).

### 9. Reports, KPIs and printable documents
KPIs: execution rate per chapter; committed-not-spent; average days per station; return rate and top reasons; overdue advances; fee collection rate; reconciliation drift; requests answered within SLA.

Printables (cover sheets and data only; official ع.ح forms are never reproduced): مذكرة عرض بطلب الصرف؛ إفادة بتوافر الاعتماد المالي؛ بيان الارتباطات؛ كشف حساب البند؛ بيان موقف الموازنة حسب الأبواب؛ كشف استحقاق مكافآت؛ بيان مفردات مرتب؛ طلب سلفة مؤقتة؛ كشف تسوية سلفة؛ كشف استعاضة السلفة المستديمة؛ إفادة سداد الرسوم الدراسية؛ بيان الموقف المالي لإخلاء الطرف؛ بيان إيرادات ومصروفات المحفظة؛ تقرير الموقف المالي للعميد؛ محضر مطابقة.

### 10. Edge cases and acceptance criteria
- **FIN-AC1** Given a `block` line with 10,000 available, when a Unit Head submits 12,000, then submission stops, shortfall 2,000 is shown and "طلب تعزيز" is offered.
- **FIN-AC2** Given AC1, when the Head proceeds on official balance typing 15,000, then the SpendFile is `reserved`, a Reconciliation opens and the Dean's page lists the action.
- **FIN-AC3** Given a `reserved` file, when moved without a commitment number or either ticked statement, then the move is refused.
- **FIN-AC4** Given a file committed at 5,000, when paid at 4,600, then spent is 4,600 and 400 returns to available; when cancelled instead, 5,000 returns.
- **FIN-AC5** Given an approver with ceiling 50,000 and a file of 80,000, then he cannot approve and the file routes to the next AuthorityLimit holder, or to "university" if none.
- **FIN-AC6** Given a file returned from `at_accounting_unit` with a reason, then the reason is counted, the preparer is notified and resubmission re-enters `at_accounting_unit`.
- **FIN-AC7** Given a `refused` file, when an override is recorded without decision reference, then it is rejected.
- **FIN-AC8** Given a file lacking the order number or either signature mark, then it cannot become `payment_ordered`; without an official reference it cannot become `paid`.
- **FIN-AC9** Given the preparer of a file, when he opens it as reviewer, then pass and return are disabled.
- **FIN-AC10** Given a temporary advance past its due date, then it is `overdue`, shows on the holder's Person 360, and his new advance request is refused.
- **FIN-AC11** Given two co-supervisors and a recorded master's defence, when a sheet is generated, then each gets EGP 200, reduced so neither exceeds the annual cap.
- **FIN-AC12** Given an approved InstallmentPlan, when instalment 1 is paid, then the charge is `partially_paid` and `finance_clearance_step` still fails.
- **FIN-AC13** Given a reduction that makes available negative, then the line turns red, nothing is deleted and affected files are listed.
- **FIN-AC14** Given a Receipt of 1,000 on a wallet split 70/15/15 (faculty/university/Treasury), then three share entries exist and spendable balance rises by 700.
- **FIN-AC15** Given a `special_unit` wallet dated 2023 without a law reference, when activated, then activation is refused.
- **FIN-AC16** Given next year's tree differs, then last year's files keep their codes; a refund approved after year close is recorded in the current year, linked to the original payment.

### 11. Glossary
| Arabic | Key | Meaning |
|---|---|---|
| الباب / المجموعة / البند / النوع | `chapter / group / item / type` | Four levels of the economic classification |
| الارتباط | `commitment` | Certified earmarking before any undertaking |
| السلطة المختصة | `authority` | Whoever is empowered to approve the amount |
| استمارة 50 ع.ح / 132 ع.ح | `payment_form` | Goods-and-services / wages payment forms |
| أمر الدفع الإلكتروني | `payment_order` | Two-signature electronic payment instruction |
| ممثل وزارة المالية (مدير الحسابات) | `mof_representative` | Prior control and second signature |
| السلفة المستديمة / المؤقتة | `permanent / temporary advance` | Standing float / one-purpose advance |
| الاستعاضة | `replenishment` | Topping the imprest back up |
| الصناديق والحسابات الخاصة / وحدة ذات طابع خاص | `special_fund / special_unit` | Own-resource accounts and self-financed units |
| التعزيز / المناقلة | `reinforcement / transfer` | Increase to / movement between lines |

### 12. Assumptions to confirm with the faculty
1. Whether the faculty hosts an accounting unit; the Dean's and Vice Deans' ceilings in the University President's delegation decision (ships empty: nobody can approve until entered).
2. The department's internal desks (seeded: الموازنة والارتباط، الحسابات، المراجعة، الاستحقاقات، الخزينة والتحصيل).
3. Permanent-imprest amount, permitted uses, per-payment limit and replenishment rhythm; the temporary-advance deadline; the reading of the EGP 16,000 / 20,000 bands in Regulation arts. 80–81.
4. Formulas and rates for exam work, overload hours, quality, incentives and publication; tax and stamp deductions; whether the arts. 293–295 amounts were raised.
5. Revenue shares of each special fund, special-character unit and paid programme; whether the 15% Treasury share applies to each; status of units created before 9 February 2022.
6. Fee amounts, channels, instalment, exemption and refund rules, and the Social Solidarity Fund procedure (owned by Youth Welfare).
7. The Regulation's Annex 1 code tree (import from the university); the within-chapter transfer ceilings of Regulation art. 57; whether shares arrive by item, chapter or programme.
8. Whether the MoF representative will log in as observer.

---

## B3 — Procurement & Supplies and Warehouses & Custody (المشتريات والتوريدات — المخازن والعهد)

### 1. Purpose and real-world context
Faculty supplies follow one chain: need request (طلب احتياج) → annual needs plan (خطة الاحتياجات السنوية) → contracting → inspection and receipt (الفحص والاستلام) → addition (إضافة) → issue (صرف) to a custodian (صاحب العهدة) → stocktaking (الجرد) → scrapping and sale (التكهين والبيع). Purchasing and stores usually form one administration under the Faculty Secretary (أمين الكلية). Legal basis: Law 182/2018 on public contracting and its Executive Regulation (Finance Minister Decree 692/2019; Law 188/2020 amended the law without changing value thresholds); Law 5/2015 (Egyptian-product preference); the Government Warehouses Regulation (لائحة المخازن الحكومية, 1948, as amended); Finance Minister Decree 73/2024 (Executive Regulation of Public Finance Law 6/2022) on commitments, counts and losses; Prime Minister Decree 4498/2023 on checking stock before purchase and on stagnant items. The competent authority (السلطة المختصة) is normally the University President; the Dean acts only within recorded delegations. Publication happens on the Public Procurement Portal (بوابة التعاقدات العامة) and payment through GFMIS: the platform is the faculty's internal record, guide and printer of official papers and replaces neither. A Cabinet decision published 2 December 2026 charges the General Authority for Government Services (الهيئة العامة للخدمات الحكومية — GAGS) with automating and centrally linking government warehouses, so every register must be exportable.

Pain points: each movement is hand-written in several ledgers and retyped in a desktop program; custody sits in per-person paper files and delays clearance (إخلاء طرف); nobody sees stock before buying; stagnant stock accumulates; labs do not know what they hold or who answers for it.

### 2. Signature ideas
- **Three big verbs** — the storekeeper's home is استلام / صرف / ارتجاع; each is a short wizard ending in one plain confirmation sentence and the familiar printed form (the **paper twin**).
- **Asset identity card (بطاقة هوية الأصل)** — a QR label on every permanent item opens its photo, custodian, room, warranty and maintenance history.
- **My custody (عهدتي)** — every person sees, room by room, what is registered on them, confirms with one tap and edits what is under them.
- **Stores first (المخزن أولاً)** — every need line is checked against stock; the legally required "not in stock" signature is one tap.
- **Needs basket (سلة الاحتياجات) and method advisor (مرشد طريقة التعاقد)** — identical needs merge into one plan line; value and nature yield the lawful methods, approver and committees.
- **Shelf view (أرفف المخزن) and scan stocktake (الجرد بالمسح)** — shelves of photo boxes coloured by min–max; counting is scan-and-watch.
- **Handover countdown** — Personnel dates start custody handover early; the clearance line answers itself.
- **Stagnant radar (رادار الرواكد)** — idle items are flagged and exported as the GAGS statement.

### 3. Roles and permissions
Two `service_department` Unit Templates — Procurement & Supplies (`procurement`, المشتريات (التوريدات)) and Warehouses & Custody (`warehouses`, المخازن) — which the Organization Setup Wizard may merge into one Unit. Committees are Units of kind `committee`, created from the catalog template `adhoc_committee` (per case) or as custom standing committees; their sessions and minutes are the Councils module's. Each Unit's Regulation & Guide page is seeded with how to request items, issue days and required papers; People served lists custodians and requesting Units.

|Role|Can view|Can do|Delegable by Unit Head|
|---|---|---|---|
|Requester (authorised Member of any Unit)|Own Unit's requests; stock availability|Create need, issue and return requests|Yes|
|Unit Head|Unit requests; custody located in the Unit's Spaces|Approve Unit requests; nominate custodians|Approval only|
|Custodian (صاحب العهدة), including Space Keeper (أمين المعمل)|Everything in his custody and its sub-custody|Acknowledge; edit descriptive fields; move items between his Spaces; assign sub-custody; request transfer or return; report loss; propose scrapping|No (personal)|
|Storekeeper (أمين المخزن)|Assigned warehouses|Provisional receipt; post addition, issue, return; count; print labels; certify "not in stock". Cannot approve, or edit posted movements|No; replaced only by handover|
|Warehouses Head (رئيس المخازن)|All warehouses; custody ledger|Approve issue, return, transfer; open stocktakes; manage catalog, shelves, min–max; answer clearance|Yes, except reversals|
|Inventory Controller (مراقب المخزون)|Everything, read-only|Reconcile; approve reversals|No|
|Procurement Officer (مسؤول المشتريات)|Plan, cases, suppliers|Prepare plan, cases, offers, supply orders|Yes|
|Procurement Head (رئيس قسم المشتريات)|Same|Submit plan and cases; answer supplier complaints|Preparation only|
|Committee member|Assigned case only|Record and sign minutes|No|
|Faculty Secretary|Everything|Route; form committees when delegated|Core Delegation|
|Dean|Everything|Approve per approval matrix; form committees; approve write-offs|Core Delegation|
|Auditor (the core `auditor` role, extended here to read warehouse and procurement records)|Everything in these two Units and their AuditLog entries|Nothing|No|

### 4. Data entities and state machines
- **Item (دليل الأصناف)**: code, name, unit of measure, class `permanent` (مستديم) | `consumable` (مستهلك), category, `tracked_individually`, min, max, photo, `common_use`.
- **Warehouse (مخزن)**: type `permanent|consumable|scrap_stagnant`, storekeepers, issue days. **Shelf (رف)**: label, order.
- **StockMovement** (immutable): type `opening_balance|addition|issue|return|transfer|count_adjustment|write_off|reversal`, Item, quantity, warehouse/shelf, source document, poster, approver, time. Balances derive only from movements.
- **NeedRequest** with **NeedLine**s (Item or free text, quantity, specification, justification, urgency). The `need_request` Request uses only the engine's statuses: `unit_approved` and `in_progress` are SubStatus labels under `under_review`, `closed` is the engine's `completed`, and `rejected` and `cancelled` are the engine's own. Line: `pending_stock_check → from_stock → issued`, or `pending_stock_check → to_purchase → in_plan → in_case → received → issued` (`in_plan` skipped when urgent); exit `dropped` (reason).
- **AnnualNeedsPlan**: fiscal year, lines (Item, total, per-Unit breakdown, estimate, proposed method, MSME flag), portal reference. `draft → consolidated → approved → published → closed`; `published → amended → approved`.
- **ProcurementCase (ملف شراء)**: subject, NeedLines, nature `goods|services|works`, estimated value, method, justification, matrix rule applied, committees, Financial Affairs SpendFile reference and commitment number, portal reference, method checklist, Offers, award, guarantees (type, amount, expiry, returned), complaint-window end. `draft → stock_cleared → budget_confirmed → method_approved → sourcing → awarded → ordered → receiving → closed`; `on_hold` (open complaint) returns to the previous state; `cancelled` from any state before `ordered` releases the reservation.
- **Supplier**: tax and commercial registration, governorate, MSME flag, local-product flag, portal registration, rating. **Offer**: supplier, priced lines, compliant flag, Egyptian-content flag. **SupplyOrder (أمر التوريد)**: supplier, lines, prices, delivery date, warranty terms; `issued → partially_received → completed|cancelled`.
- **GoodsReceipt (استلام)** (called Receipt in this chapter; distinct from Financial Affairs' RevenueReceipt): source `supply_order|university_transfer|donation|imprest_purchase`, provisional-receipt time, committee, per line {delivered, accepted, rejected, deduction %, reason}, invoice, signed-minutes scan, `direct_delivery` flag. `provisional → under_inspection → decided → posted`; `decided → closed_rejected` when nothing is accepted.
- **Voucher**: kind `addition` (إذن إضافة) | `issue` (إذن صرف) | `return` (إذن ارتجاع) | `transfer` (إذن تحويل); yearly serial per warehouse; posts StockMovements. `draft → posted → acknowledged` (issue only); `posted|acknowledged → reversed`.
- **Asset (أصل)** — the asset register: QR tag, Item, serial, value, acquisition date, source Receipt, Space (Spaces & Labs entity), custodian, warranty end, photos. `in_stock ⇄ in_custody`; either `→ scrap_proposed → written_off → disposed`; `scrap_proposed →` previous state if refused; either `→ missing → in_custody` (found) or `written_off`.
- **CustodyRecord (قيد عهدة)** — the custody ledger: person, kind `personal|sub`, parent record, Asset or Item + quantity, Space, start, end, acknowledgement (in-app or signed scan). `pending_ack → active|declined` (a declined issue is reversed; a declined transfer leaves custody with the sender); `active → closing → closed`; `closing → active` if the transfer or return is refused.
- **CustodyHandover (محضر تسليم وتسلم)**: from, to, records, committee, reason `retirement|transfer|long_leave|role_change|death|absence`. `draft → counted → signed → applied`.
- **Stocktake (جرد)**: type `opening|annual|periodic|surprise|handover`, scope (warehouse, Space or person), committee, freeze time, lines (book, counted, variance, resolution). `planned → counting → review → approved`; `planned|counting → cancelled`.
- **LossDamageCase (فقد/تلف)**: Asset or Item + quantity, custodian, cause, police-report reference, notification checklist, committee opinion, decision `charge_custodian|waive|repair|found`, amount. `reported → under_review → decided → closed`.
- **DisposalCase (تكهين وتصرف)**: items, class `surplus|stagnant|scrap|scrap_metal`, technical report, minutes, approval, route `public_auction|local_auction|direct_sale|via_GAGS|transfer_to_entity|destroy`, base price, proceeds, treasury receipt number. `proposed → inspected → approved → disposing → completed`; `inspected → rejected`.
- **ApprovalMatrixRule (مصفوفة الاعتماد)**: nature, method, value band, approver (internal Position, or `external` authority with decision number, date and scan), `delegable`, committee requirements, citation, effective dates. **OfficialFormMap**: document type → Arabic title, form number, `number_confirmed`.

Maintenance tickets, condition and in-room position belong to the Spaces & Labs and Maintenance chapters and link to Asset.

### 5. Services and request types
|Arabic name|Key|Who can apply|Required documents|Workflow and approvers|Referral targets|SLA|
|---|---|---|---|---|---|---|
|طلب احتياج|`need_request`|Unit Heads, authorised Members; created automatically from an approved `equipment_need` (Spaces & Labs)|Specification|Unit Head → Storekeeper stock check → Procurement Head|Financial Affairs, Dean|5 days|
|طلب صرف أصناف|`issue_request`|Employees, teaching and assistant staff; Maintenance `spare_parts_issue` arrives as this type|—|Unit Head → Warehouses Head → Storekeeper marks "جاهز للاستلام" → receiver acknowledges|Procurement if out of stock|2 days|
|طلب ارتجاع أصناف|`return_request`|Custodians|Condition note|Storekeeper inspects → Warehouses Head|Maintenance|3 days|
|طلب نقل عهدة|`custody_transfer`|Custodian, Unit Head|—|Recipient accepts → Unit Head → Warehouses Head|—|3 days|
|طلب تصحيح بيانات أصل|`asset_correction`|Custodian|Photo|Warehouses Head|—|3 days|
|بلاغ فقد أو تلف|`loss_damage_report`|Custodian, Storekeeper|Statement; police report if theft|Warehouses Head → committee → Dean|Legal Affairs, Financial Affairs|15 days|
|طلب تكهين|`scrapping_request`|Custodian, Unit Head, Storekeeper; Maintenance `scrap_proposal` arrives as this type|Technical report|Committee → Dean|Maintenance, Procurement|30 days|
|طلب شراء عاجل|`urgent_purchase`|Unit Heads|Justification|Stock check → Procurement Head → approver per matrix|Financial Affairs|3 days|
|بيان عهدة|`custody_statement`|Any custodian|—|Automatic|—|Instant|
|تظلم مورد|`supplier_complaint`|External|Grounds|Procurement Head → competent authority|Legal Affairs|5 days|

Clearance and fault reporting are not request types here: the Warehouses line of Personnel Affairs' `clearance` is answered by PRW-R26, and the asset card opens Maintenance's `fault_report`.

### 6. Screens
1. **Warehouses home** — three large tiles استلام / صرف / ارتجاع, then smaller tiles الأرفف، الجرد، العهد، التكهين، التقارير, each with a pending counter, above a list "المطلوب منك اليوم". Empty: "لا توجد أعمال معلّقة".
2. **Receive wizard (استلام)** — choose source → enter delivered quantities on a large keypad (prints the provisional receipt) → committee result per line → upload signed minutes → confirmation sentence → post. Permanent items become Assets with a label sheet; "تسليم مباشر للجهة الطالبة" posts addition and issue together. Error: "الكمية أكبر من أمر التوريد".
3. **Issue and return (صرف / ارتجاع)** — queue of approved requests; tap one → confirm quantities, custodian and Space → sentence such as "سيُصرف 5 علب حبر إلى قسم علوم الحاسب" with the button «تأكيد الصرف» → post and print. No typing except quantities. Insufficient balance shows the available quantity and offers "صرف جزئي".
4. **Shelf view** — warehouse tabs; shelves as rows of item boxes (photo, balance, green/amber/red level); tap → item card with movement history; search by name, code or scan. Empty: "لا توجد أصناف بعد — إضافة أول صنف".
5. **Custody (العهد)** — tabs بالأشخاص / بالأماكن / بانتظار الإقرار / مغادرون قريبًا; row actions نقل / ارتجاع / طباعة بيان. Empty tab: "لا توجد عهد في هذا التبويب".
6. **My custody (عهدتي)** — for every user: photo cards grouped by Space with "أُقرّ بالاستلام"; per item: edit photo, note, position and condition, move to another of my Spaces, assign sub-custody, report fault or loss. Empty: "لا توجد عهدة مسجّلة باسمك".
7. **Asset identity card** — signed-out: name, tag, faculty, fault button; signed-in: custodian, Space, warranty countdown, maintenance timeline, movements. Unknown tag: "الملصق غير مسجّل".
8. **Stocktake** — create (type, scope, committee) → count by scan or keypad per shelf or room with a progress bar → variance table (shortage red, surplus blue, each with icon and text) with one resolution per line → approve and print. Works offline and synchronises later.
9. **Needs basket and annual plan** — needs grouped by Item with each Unit's quantity; multi-select → add to plan or start a case; plan table by category with MSME gauge and export. Empty: "لا توجد احتياجات معتمدة بعد".
10. **Procurement case** — vertical stepper; method advisor panel; budget light from Financial Affairs; committees tab; offers comparison (lowest compliant highlighted, local-preference adjustment shown); deadline chips. A blocked step states the missing item, e.g. "بانتظار الارتباط المالي".
11. **Scrapping and disposal** — cases as cards by state; stagnant radar list with "بدء إجراء التصرف". Empty: "لا توجد أصناف راكدة".
12. **Settings** — approval matrix, thresholds, form map, catalog, shelves, issue days, stagnant period, and the **opening-balance wizard** (spreadsheet import or opening Stocktake).

Posted documents show "عكس القيد", never "تعديل".

### 7. Business rules
The system must enforce every rule below. Every number is an effective-dated setting that keeps its citation in help text.
- **PRW-R1** `[LAW]` A NeedLine enters a plan or case only after a stores official records that no similar or substitute item is in stock; the record prints as his signature on the purchase request (Reg. 692/2019 Arts. 13–14; Decree 4498/2023 Art. 7).
- **PRW-R2** `[LAW]` A case passes `budget_confirmed` only with a Financial Affairs commitment number (Decree 73/2024 Arts. 53–54).
- **PRW-R3** `[LAW]` The plan is built from Unit needs, approved by the competent authority and published; the portal reference is recorded and the amended plan is re-published at fiscal-year start (Law 182/2018 Art. 9; Reg. Art. 13).
- **PRW-R4** `[LAW]` Any method other than public tender needs a written justification and competent-authority approval; an approved method cannot be converted — cancel and reopen (Art. 7). Direct agreement also cites a case chosen from a configurable list (Art. 62).
- **PRW-R5** `[LAW]` Seeded, effective-dated thresholds: local tender ≤ 4,000,000, restrictable to MSMEs ≤ 2,000,000 (Art. 59); direct agreement ≤ 1,000,000 for goods and services and ≤ 5,000,000 for works by the head of authority, ≤ 10,000,000 / 20,000,000 at minister level, above that the Cabinet; low-value purchases ≤ 20,000 each and ≤ 100,000 per fiscal year (Art. 63).
- **PRW-R6** `[LAW]` Direct-agreement approval cannot be delegated except for low-value purchases; other powers may be delegated only to leadership-post holders (Arts. 63, 81). Matrix rows for direct agreement above the low-value band are locked `delegable = no`.
- **PRW-R7** `[DEFAULT]` Seed matrix: low-value → Dean under a recorded delegation; every other band → University President as `external` approver.
- **PRW-R8** `[LAW]` Low-value purchases go through a standing committee that records a market-price check and the supplier's tax registration (Reg. Art. 135).
- **PRW-R9** `[LAW]` Opening and award committees are separate above 300,000; the approver of a committee's work cannot be its chair (Art. 28). A Ministry of Finance representative is required above 1,000,000 and a State Council member above 2,000,000; a session cannot be recorded without them (Art. 29); invitations are due 10 days ahead (Reg. Art. 61).
- **PRW-R10** `[LAW]` An offer with the required Egyptian industrial content ranks as lowest if priced ≤ 15% above the lowest non-compliant offer (Art. 35; Law 5/2015).
- **PRW-R11** `[LAW]` The plan shows the MSME share against 20% and produces a quarterly report (Art. 75; Reg. Art. 163).
- **PRW-R12** `[LAW]` Complaints are accepted for 7 days from the day after notification and put the case `on_hold`; the reply report is due in 5 days (Law Art. 39; Reg. Arts. 6, 69).
- **PRW-R13** `[LAW]` `common_use` Items (seed: computers, printers, scanners, photocopiers, air conditioners, paper, LED lamps) are bought centrally by GAGS; a faculty case containing them requires a recorded exception (Decree 4498/2023 Art. 8).
- **PRW-R14** `[LAW]` Inspection committee = stores manager (chair), technical member(s), a requesting-Unit member and the storekeeper; whoever prepared the specifications or sat on the award committee cannot be a member (Reg. Art. 107).
- **PRW-R15** `[LAW]` A provisional receipt precedes inspection; inspection is due by the next working day; minutes go to Financial Affairs, Warehouses and the Inventory Controller (Reg. Arts. 109–110).
- **PRW-R16** `[LAW]` Acceptance with deduction is allowed only up to 10% variance and with the supplier's written consent (Reg. Art. 112).
- **PRW-R17** `[LAW]` Rejection creates a written notice by the next day and a 7-day withdrawal deadline (Reg. Art. 113).
- **PRW-R18** `[LAW]` A payment-due alert fires 30 days after acceptance (Reg. Art. 93).
- **PRW-R19** `[DESIGN]` No stock enters without a posted Receipt or approved Stocktake, none leaves without a posted Voucher, and no balance goes negative.
- **PRW-R20** `[DESIGN]` Movements are immutable; a correction is a reversal with reason, approved by the Inventory Controller. Poster ≠ approver; purchaser ≠ inspection chair.
- **PRW-R21** `[DEFAULT]` Issuing a permanent Item requires a staff custodian and a Space and creates a CustodyRecord `pending_ack`; consumables create none; students never hold custody.
- **PRW-R22** `[DESIGN]` Every Asset always has exactly one Space and one accountable person: the storekeeper while `in_stock`, the custodian otherwise.
- **PRW-R23** `[DESIGN]` A custodian may edit photo, note, in-room position and condition, and move items between Spaces he keeps; quantity, value, serial and custodian change only through requests.
- **PRW-R24** `[DESIGN]` Sub-custody hangs one level under a personal custody; the parent stays accountable.
- **PRW-R25** `[DEFAULT]` Unacknowledged custody is reminded after 3 days and escalated to the Unit Head after 7; the storekeeper may upload the signed printout instead.
- **PRW-R26** `[DEFAULT]` The Warehouses clearance line is `cleared` only with zero open CustodyRecords and no open LossDamageCase.
- **PRW-R27** `[DEFAULT]` The handover wizard starts 60 days before retirement and on transfer or leave over 30 days; a storekeeper change requires a handover Stocktake.
- **PRW-R28** `[LAW]` Periodic and surprise counts are mandatory and fixed assets are counted at each fiscal-year end (Decree 73/2024 Arts. 73–74). `[DEFAULT]` Annual count 30 June; quarterly reconciliation.
- **PRW-R29** `[DESIGN]` Movements in a scope under count are frozen; every variance needs a resolution: shortage → LossDamageCase, surplus → count adjustment.
- **PRW-R30** `[LAW]` Theft, embezzlement, fire or negligence opens a checklist: same-day notice to the Ministry of Finance, the Central Auditing Organisation, the Public Prosecution and GAGS, and to the custodians' insurance fund within 15 days (Decree 73/2024 Art. 87). `[DEFAULT]` A waiver records the financial controller's approval; seeded ceiling EGP 3,000 (Art. 80).
- **PRW-R31** `[LAW]` Alert when items decided surplus or scrap have no disposal submitted within 12 months (Reg. Art. 140).
- **PRW-R32** `[DEFAULT]` Stagnant = no movement for 24 months; the statement is exportable for GAGS.
- **PRW-R33** `[LAW]` A sale needs a committee base price and a direct sale cannot go below it (Reg. Art. 148); completion requires the treasury receipt number.
- **PRW-R34** `[DEFAULT]` Voucher serials restart each fiscal year (1 July) per warehouse.
- **PRW-R35** `[DESIGN]` Prints carry the Arabic title, a QR back-link and signature blocks; the form number prints only when `number_confirmed`; each document type has a "signed scan required" switch.

### 8. Integrations and notifications
- **Unified Request Engine**: all section 5 types and referrals. **Person 360 Profile**: custody list and history, loss cases, clearance status.
- **Financial Affairs**: this chapter stores no budget balances. Each case links to one SpendFile: opening a case creates a `spend_request` (reservation) on the requesting Unit's behalf, and a `spend_request` referred by Financial Affairs opens a case already linked. The commitment number returns (PRW-R2); an estimate increase triggers a re-check. A posted Receipt sends the payment package (supply order, invoice, minutes, addition voucher) and receives the payment-order reference. Sale proceeds and custodian charges go out as notices.
- **Spaces & Labs**: Space is the only location list. A Space's contents are the Assets and quantity CustodyRecords located there; SpaceItem points to them and holds condition and in-room position, edited from My custody. Space Keepers are custodians or sub-custodians.
- **Maintenance**: the asset card shows maintenance history read-only; `spare_parts_issue` and `scrap_proposal` arrive as referrals; write-offs, transfers and stocktake results go back. Warranty terms flow from SupplyOrder to Asset.
- **Personnel Affairs**: retirement, transfer, long-leave and death events in; clearance line `cleared|has_dues` with item list out.
- **Portal, GFMIS, GAGS**: reference numbers and exports only.
- **Notifications**: approvers and committee members — pending approval, invitation, stocktake assignment; requesters — "جاهز للاستلام"; custodians — custody awaiting acknowledgement, handover countdown, warranty ending in 30 days; Storekeeper and Warehouses Head — below minimum, inspection due, stagnant and disposal alerts; Procurement Head — payment due, complaint received, guarantee expiring.

### 9. Reports, KPIs and printable documents
KPIs: need-to-issue time; needs met from stock %; plan execution %; MSME share; items below minimum; unacknowledged custody; count accuracy; stagnant value; open loss cases; Assets without photo.

Printables (seeded form numbers are unconfirmed, editable metadata): طلب احتياج؛ خطة الاحتياجات السنوية؛ مذكرة العرض على السلطة المختصة؛ محضر فتح المظاريف؛ محضر لجنة البت؛ أمر التوريد؛ إيصال استلام مؤقت؛ محضر الفحص والاستلام (12 مخازن)؛ إذن إضافة (112 ع.ح)؛ إذن صرف (111 ع.ح)؛ إذن ارتجاع (187 ع.ح)؛ إذن تحويل؛ صفحة دفتر العهدة (118 ع.ح)؛ دفتر الشطب (115 ع.ح)؛ استمارة العهدة الشخصية (193 ع.ح)؛ بيان عهدة؛ بيان محتويات المعمل/القاعة؛ محضر تسليم وتسلم؛ كشف الجرد (121 ع.ح)؛ محضر الجرد (6 مخازن)؛ كشف العجز والزيادة (122 ع.ح)؛ محضر فقد/تلف؛ محضر التكهين؛ بيان الأصناف الراكدة؛ محضر البيع؛ ملصقات QR.

### 10. Edge cases and acceptance criteria
- **PRW-AC1** Given stock ≥ the requested quantity, when the Storekeeper checks a NeedLine, then it becomes `from_stock`, an issue request exists and the line never reaches the basket.
- **PRW-AC2** Given three Units need the same Item, then the basket shows one line with the total and each Unit's share.
- **PRW-AC3** Given goods estimated at 1,200,000, when the advisor runs, then head-of-authority direct agreement is not offered and the Ministry of Finance representative is marked required.
- **PRW-AC4** Given low-value purchases totalling 90,000 this fiscal year, when a 15,000 low-value case is opened, then it is refused showing the remaining 10,000.
- **PRW-AC5** Given a direct-agreement matrix row above the low-value band, when an admin marks it delegable, then saving is refused citing Art. 63.
- **PRW-AC6** Given no commitment number, when a case is moved to method approval, then it is blocked with "بانتظار الارتباط المالي".
- **PRW-AC7** Given a threshold edited with an effective date, then earlier cases keep the rule in force at their approval.
- **PRW-AC8** Given 8 of 10 units accepted, when the Receipt is posted, then stock rises by 8, a rejection notice with a 7-day deadline exists, the order is `partially_received` and Financial Affairs receives a package for 8.
- **PRW-AC9** Given a person who prepared the specifications, when added to the inspection committee, then the addition is refused.
- **PRW-AC10** Given a permanent Item without custodian or Space, when an issue is posted, then it is blocked with "برجاء اختيار صاحب العهدة والمكان".
- **PRW-AC11** Given a Space Keeper opening My custody, then he sees every item in his Spaces grouped by room, can change position and photo and move an item between his rooms, and cannot change quantity or custodian.
- **PRW-AC12** Given a person with open custody, when Personnel Affairs opens clearance, then the Warehouses line is `has_dues` listing the items with a transfer shortcut, and becomes `cleared` automatically at zero.
- **PRW-AC13** Given a signed-out QR scan, then only the public card and fault button appear.
- **PRW-AC14** Given a scope under count, then issues from it are blocked until approval or cancellation.
- **PRW-AC15** Given a shortage at approval, then a LossDamageCase exists and the balance changes only after its decision.
- **PRW-AC16** Given a wrong posted voucher, when corrected, then a reversal and a new voucher exist and the original stays visible.
- **PRW-AC17** Given a custodian who died or is absent, then the Warehouses Head runs a committee handover without acknowledgement, recorded as such.
- **PRW-AC18** Given no connectivity during a count, then counts are kept on the device and sent later; duplicates are rejected.
- **PRW-AC19** Given first-time setup, when the opening Stocktake is approved, then `opening_balance` movements and `active` CustodyRecords exist and posting becomes available.
- **PRW-AC20** Given an unconfirmed form number, then the print shows the Arabic title without a number.
- **PRW-AC21** Given a Maintenance `scrap_proposal`, then a DisposalCase `proposed` carries its technical report; on write-off the item leaves the Space contents and stays in history.
- **PRW-AC22** Given an approved issue request, then the Storekeeper completes the issue typing nothing but quantities.

### 11. Glossary
|Arabic|Key|Meaning|
|---|---|---|
|طلب احتياج|`need_request`|A Unit's request for items|
|خطة الاحتياجات السنوية|`annual_needs_plan`|Consolidated yearly plan|
|السلطة المختصة|`competent_authority`|Authority entitled to approve contracting|
|مصفوفة الاعتماد|`approval_matrix`|Who approves which method and value band|
|اتفاق مباشر|`direct_agreement`|Contracting without tender|
|مشتريات قليلة القيمة|`low_value_purchase`|Small direct purchases within the legal cap|
|مناقصة محلية|`local_tender`|Tender among suppliers of the governorate|
|لجنة البت|`award_committee`|Evaluates offers and recommends award|
|أمر التوريد|`supply_order`|Order issued to the supplier|
|محضر الفحص والاستلام|`inspection_minutes`|Acceptance record|
|إذن إضافة / صرف / ارتجاع|`addition` / `issue` / `return`|Stock in / out / back|
|أمين المخزن|`storekeeper`|Personally liable keeper of a warehouse|
|عهدة شخصية / فرعية|`personal` / `sub`|Items on a person / under another custodian|
|تسليم وتسلم|`custody_handover`|Formal transfer of custody|
|إخلاء طرف|`clearance`|Proof of no outstanding custody|
|مستديم / مستهلك|`permanent` / `consumable`|Item classes|
|عجز / زيادة|shortage / surplus|Count variances|
|رواكد / كهنة / خردة|`stagnant` / `scrap` / `scrap_metal`|Disposal classes|
|تكهين|`scrapping`|Declaring unfit and writing off|

### 12. Assumptions to confirm with the faculty
1. **Form numbers.** The Warehouses Regulation text was not obtained. 111, 112, 118, 121, 122, 187 ع.ح and "6 / 12 مخازن" come from practitioner guides; 115 and 193 ع.ح also appear on public-authority and university pages. Confirm each against the faculty's printed books.
2. **Approval matrix.** Whether the University President holds the head-of-authority or the minister-level ceiling, and which powers he has delegated to the Dean.
3. Whether the 100,000 low-value cap is counted per faculty or per university.
4. Warehouse rules not traced to an article (custody on issue, zero-custody clearance, 30 June, quarterly reconciliation) are defaults.
5. The December 2026 GAGS decision was confirmed from press only; its number and data format are unknown, so exports are generic.
6. The 60-day handover lead, 24-month stagnant period and 3/7-day reminders are our defaults.
7. No portal or GFMIS interface exists; only reference numbers are stored.
8. Law 5/2015 content certification is recorded as an offer flag only.
9. The EGP 3,000 waiver ceiling belongs to ministry-level financial controllers; confirm the faculty's.
10. Whether common-use items reach the faculty through the university's central stores.
11. Guarantee percentages, delay penalties and insurance-fund premiums are entered or handled outside, not calculated.

---

## B4 — Student Affairs: Admission, Student File and Student Services (شؤون الطلاب)

### 1. Purpose and real-world context
The Student Affairs Unit (إدارة شؤون التعليم والطلاب; Unit Template key `student_affairs`, `kind=service_department`, under the Vice Dean for Education and Student Affairs) owns the undergraduate student from nomination by the Coordination Office (مكتب التنسيق) until file withdrawal: new-student enrollment, the student file (ملف الطالب), yearly enrollment status (حالة القيد), military follow-up, official documents, transfers and discipline records. Registration (`academic_advising`), Control (`control`), postgraduate, Youth Welfare (`youth_welfare`), Medical Clinic (`medical_clinic`) and Financial Affairs (`financial_affairs`) matters appear only as integration points.

Today the student prints the final nomination card (بطاقة الترشيح) once the proximity-transfer stage (تقليل الاغتراب) ends; universities receive the nominated-students list as a data file. The student types data on a portal, prints a form, books the medical examination, pays and hands in originals. Existing systems: "Ibn Al-Haytham" (ابن الهيثم) at Capital University preloads data and takes e-payment but uses the national ID as both username and password; Ain Shams Engineering requires typing, uploading, printing and an envelope; Benha's certificates application offers requests, e-payment and tracking; Assiut (April 2026) prints QR-verified graduation certificates.

Legal basis: Universities Law 49/1972; its Executive Regulation (Presidential Decree 809/1975; art. 80 replaced by Prime Minister Decree 1474/2015); Military and National Service Law 127/1980; Military Education Law 46/1973; Supreme Council of Universities (SCU) decisions.

Pain points: data typed twice; no feedback per paper; unclear responsibility per datum; originals untracked; military ages followed by hand; certificates retyped.

### 2. Signature ideas
- **Two-key data (قاعدة المفتاحين).** Every field has one declared source — imported, derived, student, staff or integration — and is final only when the student has declared it and an employee has matched it against the original (مطابقة على الأصل). Nobody types what the system knows.
- **Admission Journey (رحلة القبول).** The existing roadmap component (plain fallback: a vertical timeline) with one "next step" button; medical and fees are side branches in any order.
- **Digital folder (ملف القيد الإلكتروني).** The UX chapter's File folder metaphor; each paper is a sheet with a status chip drawn as a stamp (مقبول / مرتجع / ناقص), plus an originals pocket (جيب الأصول) listing what the faculty physically holds.
- **Two-minute desk (شباك الدقيقتين).** A pre-verified student shows a QR ticket, hands originals, signs once, takes a receipt. Assisted registration (تسجيل بمساعدة الموظف) serves students who cannot use a phone.
- **Verification queue (قائمة المراجعة).** One paper at a time, one primary button «قبول» and one secondary «إرجاع» (UX-AC2), auto-advance.
- **Holds (حجب خدمة)** explained on a "لماذا طلبي متوقف؟" panel.
- **Military radar (رادار التجنيد).** Countdown to each legal age.
- **Yearly rollover (ترحيل القيد).** Next statuses proposed from results; humans confirm.
- **One list.** The Regulation & Guide page shows required papers from the checklist configuration.

### 3. Roles and permissions
Roles are combinable. Dean and Vice Dean are Positions; the rest are unit roles.

| Role | Can view | Can do | Delegable by Unit Head |
|---|---|---|---|
| Unit Head (مدير الإدارة) | Whole unit | Configure checklist, field sources, services, templates; assign levels and handlers; confirm enrollment batches, rollover, issued documents | Source of delegation |
| Level Officer (مسؤول الفرقة) | Files of assigned levels | Verify documents; draft status changes and documents; handle requests | Yes |
| Admission Desk Officer (موظف استقبال المستجدين) | Current admission cycle | Import; verification queue; assisted registration; receive originals | Yes |
| Certificates Officer (مسؤول الشهادات والخريجين) | Graduates; issued documents | Issue documents; file withdrawal; release originals | Yes |
| Military Liaison (مندوب التجنيد) | Military records of Egyptian students | Forms, lists, radar, military-education results | Yes |
| International Students Officer (مسؤول الوافدين) | International files | Passports, residency, ministry approvals | Yes |
| Discipline Secretary (أمين سر مجلس التأديب) | Disciplinary cases | Register cases, decisions, notifications | No — named by the Dean |
| Vice Dean for Education and Student Affairs; Dean | Everything | Approve status changes; sign documents; decide penalties within authority | Through Delegation |
| Student | Own journey, folder, holds, requests, documents | Enter own fields, upload, book, apply | No |
| Financial Affairs, Youth Welfare, Medical Clinic, Control | Enrollment lists and status | Set and lift their own holds; push fee status and fitness; results are read from the filed AcademicRecord, never pushed by Control | No |

National-ID scans are `restricted` (masked without explicit permission). DisciplinaryCase details are `vault` (REQ-R32; access list: the Discipline Secretary, the deciding authority or board members, the Vice Dean and the Dean), while the resulting enrollment status and Hold stay `restricted`. Every opening is logged (AccessLog).

### 4. Data entities and state machines
Reused, not redefined: the Unified Request Engine's Request, Referral, CouncilMemo, CouncilDecision, OfficialDocument (serial, QR), document wallet, AuditLog. Statuses carry editable Arabic labels (seeds in parentheses).

- **AdmissionCycle**: academic year, dates, desk capacity; `draft → open → closed`.
- **NominationBatch**: source (`coordination_stage | proximity_transfer | equivalent | international | transfer_in | manual`), scope (`full_list | additions`); `uploaded → previewed → confirmed | discarded`. **NominationRecord**: imported fields (STU-R2) or passport number, match result (`new | updated | duplicate | moved_out | error`).
- **StudentFile** (a Person 360 section, one per student): file number, student code, admission path (`coordination | equivalent | international | transfer_in`), four readiness flags (documents verified, medical fit, fees settled, originals received). Onboarding status: `nominated (مرشح) → account_activated (تم تفعيل الحساب) → data_completed (اكتملت البيانات) → ready_for_desk (جاهز للشباك) → enrolled (مقيد)`. Exits from any pre-enrolled status: `no_show (لم يستكمل القيد)` — reopenable to `nominated` by the Head; `moved_out (حُوِّل قبل القيد)`; `rejected (مرفوض)` with reason. After withdrawal the file is `closed (مغلق)`.
- **FieldSource** (configuration): field key → source (`imported | derived | student | staff | integration`), needs matching (yes/no).
- **DocumentRequirement** (configuration): key, Arabic name, applies-when rule, copies, original kept, supplied by (`student | staff | integration`), mandatory, expiry, auto-waive rule.
- **FileDocument** (the student-file view of one engine WalletDocument, never a second upload store: `accepted` = `verified`, `returned` = `refused`; the file adds only the checklist link and custody of the original): review status `missing (ناقص) → uploaded (قيد المراجعة) → accepted (مقبول) | returned (مرتجع, reason) → uploaded`; `accepted → expired (منتهٍ) → uploaded`; `missing ⇄ waived (معفى)`. Custody of the original: `not_required | awaited (مطلوب) | held (بحوزة الكلية) | held_elsewhere | released (سُلِّم)`.
- **EnrollmentRecord** (per student per academic year): level, program, status, attempt number, excuse count. Active statuses: `fresh (مستجد)`, `repeating (باقٍ للإعادة)`, `external (من الخارج)`, `suspended (موقوف قيده)`. Closing statuses: `graduated (خريج)`, `transferred_out (محوَّل)`, `withdrawn (سُحب الملف)`, `dismissed_academic (مفصول لاستنفاد مرات الرسوب)`, `dismissed_disciplinary (مفصول تأديبياً)`, `cancelled (ملغى قيده)`, `deceased (متوفى)`. Statuses change only through rollover or an effective StatusDecision; closing statuses except `graduated` and `deceased` reopen only by a `re_enrollment` StatusDecision.
- **StatusDecision**: type, reason, period, authority, CouncilDecision or decision number and date; `proposed → pending_council (بانتظار المجلس) → effective | refused`.
- **AttemptsPolicy** (configuration): per level — years allowed, external chances, additional chances.
- **MilitaryRecord**: papers held (نموذج 2 جند, 6 جند, 7 جند, art. 45 certificate), triple number, computed dates (ages 18, 20, ceiling), military-education result (`not_taken | passed | exempt`).
- **TransferRecord**: direction, kind (تحويل / نقل قيد), counterpart faculty, council decisions; `requested → approved | refused`; `approved → file_sent | file_received → closed`.
- **DisciplinaryCase**: violation, penalty number, deciding authority, period, guardian-notified date; `reported → under_investigation → shelved (حُفظ) | decided → notified → final`; `notified → contested → final`.
- **Hold**: the Unified Request Engine's Hold (حجب خدمة), not redefined here. This chapter only seeds reason codes on it, each mapped to an engine type and its owning Unit: `fees_due` → `financial` (Financial Affairs); `original_missing`, `data_incomplete`, `military_gap` → `documents` (Student Affairs); `penalty_active` → `disciplinary` (Student Affairs); `dues_to_unit` → `custody` (the Unit owed).
- **Appointment**: slot, QR ticket; `booked → attended | missed | cancelled`.

### 5. Services and request types
All are Unified Request Engine request types owned by this Unit. VD = Vice Dean for Education and Student Affairs; ESAC = Education and Student Affairs Committee (`education_students_committee`); FC = Faculty Council; UC = University Council. SLAs: working days, `[DEFAULT]`; fees empty until set.

| Arabic name | key | Who can apply | Required documents | Workflow steps and approvers | Referral targets | SLA |
|---|---|---|---|---|---|---|
| قيد طالب مستجد | `new_student_enrollment` | Nominated student; desk on behalf | Checklist (STU-R4) | Journey → verification → desk → Head confirms | Medical Clinic, Financial Affairs | Cycle dates |
| إفادة قيد | `enrollment_certificate` | Undergraduate | Addressee | Auto-draft → Level Officer → Head | — | 1 |
| بيان حالة | `student_status_statement` | Undergraduate, alumni | — | Officer → Head → VD | Control | 2 |
| بيان درجات | `transcript` | Undergraduate, alumni | — | Officer (filed AcademicRecord, read-only) → Head → VD | Control | 3 |
| شهادة تخرج (مؤقتة / أصلية) | `graduation_certificate` | Alumni | Photos; clearance; military-education result | Certificates Officer → Head → Dean; original: University | University | 5 / 30 |
| كارنيه الطالب / بدل فاقد | `student_card` | Enrolled student | Photo; loss report for replacement | Auto → print batch → Head | Financial Affairs | 3 |
| صورة مستند من الملف | `file_document_copy` | Undergraduate, alumni | — | Officer → Head | — | 2 |
| اعتماد استمارة (مواصلات، تدريب) | `form_endorsement` | Undergraduate | External form | Officer stamps | — | 1 |
| تعديل بيانات | `student_data_correction` | Undergraduate | Proof | Officer → Head; name, birth date, nationality: Legal Affairs opinion → Dean | Legal Affairs | 3 |
| وقف قيد | `enrollment_suspension` | Undergraduate | Proof of reason | Officer → VD → ESAC → FC; UC step beyond two years | ESAC, FC, UC | Next session |
| إعادة قيد | `re_enrollment` | Former student | Proof of reason | Head → VD → FC | FC, UC | Next session |
| عذر عن امتحان | `exam_excuse` | Undergraduate | Medical report (a `vault` field read only by the applicant and the Medical Clinic step; the officer sees only that it is attached) or official proof | Officer → Medical Clinic opinion → ESAC → FC; outcome to Control | Medical Clinic, FC, Control | Next session |
| تحويل / نقل قيد إلى الكلية | `transfer_in` | Student of another faculty | Status statement; residence proof | Eligibility → VD → FC → file requested | FC, source faculty | 10 |
| تحويل / نقل قيد من الكلية | `transfer_out` | Undergraduate | Target approval | Holds → status statement → VD → FC → file sent | FC | 10 |
| تغيير التخصص / البرنامج | `program_change` | Undergraduate | — | Academic department council → VD → FC | Department council, FC | Next session |
| إخلاء طرف | `student_clearance` | Undergraduate, alumni | — | Engine `clearance` step: one ClearanceLine per listed Unit, set automatically where its data allows; completes when all are `cleared` | Library, labs, Financial Affairs, Youth Welfare | 3 |
| سحب ملف | `file_withdrawal` | Alumni; withdrawing student | Clearance; identity | Head (VD if not graduated) → originals released | — | 3 |
| تأجيل تجنيد | `military_deferral` | Egyptian male student | نموذج 2 جند; military card copy | Military Liaison → Head | University military office | 5 |
| التربية العسكرية | `military_education_registration` | Egyptian student | ID copy; card copy; 2 photos | Military Liaison → University; result recorded | University | Per course |
| خطاب إقامة | `residency_letter` | International student | Passport | International Students Officer → Head | — | 2 |

Any document may be requested in English (name as in passport, +2 days). Complaints and grievances use the engine's generic types. Fee-relief requests received here are referred `for_action` to Youth Welfare (`solidarity_aid`) or Financial Affairs (`fee_relief`, the only fee-relief type); exam accommodations to the disability-support unit (`exam_accommodation`).

### 6. Screens
1. **Unit home**: tiles — المستجدون، المستفيدون، قائمة المراجعة، حالات القيد، التجنيد، المستندات، التحويلات، التأديب، التقارير; each shows one counter.
2. **Admission board (لوحة المستجدين)**: stations with counts; each opens a filtered list; bulk reminder. Empty: "لم يُستورد كشف الترشيح بعد" with an import button.
3. **Import wizard**: upload → map columns (remembered) → preview with match badges → confirm. Re-import shows differences; nothing is overwritten silently.
4. **Student side**: Journey map; **My data (بياناتي)** — known fields locked with a "طلب تعديل" link, student fields in three short steps (contact, guardian, photo); **My folder** — camera upload, stamp and return reason per sheet; appointment; services; documents; holds panel.
5. **Verification queue**: one document at a time; buttons قبول / إرجاع; reason chips (غير واضحة، منتهية، لا تخص الطالب، بيانات غير مطابقة). Empty: "لا توجد أوراق بانتظار المراجعة".
6. **Reception desk (شباك الاستقبال)**: scan ticket or type national ID → step 1 identity sighted → step 2 tick originals received → step 3 student signs the declaration, receipt prints. "تسجيل بمساعدة الموظف" opens the student's steps for the employee. Error: a missing original is named; the visit is saved incomplete.
7. **People served (المستفيدون)**: all students, filters (level, program, status, hold, path, nationality), bulk actions; a row opens Person 360 on the **Student File** section with vertical tabs: البيانات، الأوراق، القيد عبر السنوات (timeline), التجنيد، الرسوم الدراسية (read-only), المستندات الصادرة، الطلبات، التأديب (`vault`).
8. **Status wizard and rollover**: choose students → type and reason → attachments → CouncilMemo draft → decision → records updated. Rollover groups proposals by outcome with an exceptions tab.
9. **Documents desk**: requests, preview, approve, print batch, delivered tick.
10. **Military radar**: sorted by days to the next legal date; colour bands; exports.
11. **Discipline register** (`vault`): cases, guardian notice, deadlines.

### 7. Business rules
- **STU-R1** `[DESIGN]` First activation requires national ID, seat number and total score matching the NominationRecord, then a password and a mobile confirmed by one-time code; the national ID is never a password.
- **STU-R2** `[DESIGN]` Field sources (seed). Imported, locked: national ID, name, seat number, total, certificate, track. Derived from the 14-digit national ID, locked: birth date, gender, birth governorate. Student: contacts, address, guardian, English name, photo, employment, uploads. Staff: file number, verification, custody, military form numbers. Integration: medical fitness, fees, results, council decisions.
- **STU-R3** `[DESIGN]` Locked fields change only through `student_data_correction` or a staff edit storing old value, new value, reason and evidence.
- **STU-R4** `[DEFAULT]` Seed checklist. All: final nomination card; original secondary certificate and computerized birth certificate, 2 copies each; 2 national-ID copies; 6 photos 4×6; system-generated signed data declaration; medical fitness and fee settlement (integration). Egyptian males: نموذج 2 جند; military card (6 جند) from age 18, or police-stamped نموذج 7 جند; art. 45 certificate when over the deferral ceiling on 1 September. Employed applicants: employer permission. Equivalent certificates: twelve-year study sequence; if obtained abroad, passport, residence proof and movements certificate (شهادة تحركات); original may be `held_elsewhere`. International: ministry nomination statement, embassy-authenticated certificate, passport copy, medical examination with HIV test; no military items.
- **STU-R5** `[LAW]` Enrollment requires the secondary certificate or equivalent, medical fitness, good conduct, enrollment in one faculty only and, for employees, employer permission (Executive Regulation, enrollment conditions).
- **STU-R6** `[DESIGN]` Each paper is accepted or returned individually; return requires a reason and notifies the student. The file becomes `ready_for_desk` when every student-supplied paper is accepted or assisted registration is opened.
- **STU-R7** `[DESIGN]` The Head confirms enrollment in batches (كشف قيد المستجدين). `enrolled` requires the four readiness flags (documents verified = every mandatory paper accepted or waived; originals received = every kept original `held` or `held_elsewhere`), identity sighted at the desk and the signed declaration; a Financial Affairs relief decision counts as fees settled.
- **STU-R8** `[DESIGN]` Fields typed in assisted registration carry the employee's name.
- **STU-R9** `[DESIGN]` Originals leave custody only through `file_withdrawal` or `transfer_out`, against a signed receipt.
- **STU-R10** `[LAW]` At cycle close the Head confirms `no_show`; such a student applying the following year is treated as repeating without accepted excuse (SCU session 641, 31/12/2015).
- **STU-R11** `[LAW]` The FC may suspend enrollment for two academic years, consecutive or separate; the UC may extend in necessity (Executive Regulation art. 69). The system counts years used and adds the UC step.
- **STU-R12** `[LAW]` Year-based programs: no more than two years in one level; the FC may license sitting from outside in failed courses the following year (not preparatory or first level) and two additional external chances for pre-final and final levels; unexcused absence is failure graded "ضعيف جداً" (art. 80 as replaced by Decree 1474/2015). This seeds AttemptsPolicy; credit-hour programs take standing from the registration module.
- **STU-R13** `[DESIGN]` Rollover only proposes `dismissed_academic`; a StatusDecision makes it effective.
- **STU-R14** `[LAW]` Absence with a force-majeure excuse accepted by the FC is not a failure (art. 80); the number of such excuses may not be capped (Supreme Constitutional Court, case 297/25, 13 February 2005). The system never rejects an excuse by count. `[DEFAULT]` The excuse count is an informational flag; a setting (seed: on) adds university-level approval from the third excuse; excuses are filed within 2 days after the exam.
- **STU-R15** `[LAW]` Transfer (تحويل) between corresponding faculties needs both Faculty Councils; transfer of enrollment (نقل قيد) to a non-corresponding faculty also needs the target's minimum score of the certificate year, once only; students from institutions outside Law 49 need that minimum and are handled centrally (Executive Regulation arts. 86–87; Law 49 art. 41).
- **STU-R16** `[DEFAULT]` Transferees ≤ 20% of the target level; no requests after the first month of study (SCU, 10/3/2005). Coordination proximity transfers (once, ≤ 10% of intake) arrive as a NominationBatch.
- **STU-R17** `[DESIGN]` Approved `transfer_out` freezes the file and generates the status statement and contents list.
- **STU-R18** `[LAW]` Law 127/1980: after 18 a student enrolls or stays only with the military service card; between 20 and 30 only with an art. 45 certificate or form; no enrollment above the art. 8 ceiling on 1 September without one (art. 38). Deferral runs to age 28, or to the end of the year for a final-year student reaching it (art. 8). The faculty sends final-year lists with seat numbers (art. 17) and notifies the recruitment district within 30 days when a student is dismissed or leaves (art. 8).
- **STU-R19** `[DEFAULT]` Radar alerts 12, 6 and 3 months before each date; a `military_gap` hold blocks rollover.
- **STU-R20** `[LAW]` Egyptian students cannot graduate without passing military education (Law 46/1973 art. 1). `[DEFAULT]` Required of males; exempt: non-Egyptians, students over 35, those who served, medical cases.
- **STU-R21** `[LAW]` Penalties are the thirteen of Executive Regulation art. 126, from reprimand (تنبيه) to final expulsion. Authority (art. 127): professors and assistant professors 1–4; Dean 1–8, or all during disorder, then reported within a week to the University President (final expulsion: to the board); University President 1–12; disciplinary board all; none without written investigation hearing the student. The system refuses a decision outside the authority.
- **STU-R22** `[LAW]` Decisions go to the guardian and stay in the file, except the oral reprimand (art. 126). A student caught cheating is removed, barred from the remaining exams, failed in all courses of that exam and referred to the board (art. 125); Student Affairs records it; Control applies it.
- **STU-R23** `[LAW]` Contest windows: opposition to an in-absentia decision, 7 days (art. 128); grievance to the University President, 15 days (art. 129); appeal against a board decision to the higher disciplinary board, 15 days (Law 49 art. 184). Board: Dean, Vice Dean, most senior FC member (art. 183).
- **STU-R24** `[DESIGN]` A status change without authority, number and date stays `pending_council`.
- **STU-R25** `[DEFAULT]` An active Hold blocks its listed services exactly as the engine defines (REQ-R20): submission is refused with the Hold's Unit and message and succeeds once the owning Unit lifts it; requests already open are not affected.
- **STU-R26** `[DESIGN]` On any request a handler may reply, return it naming the papers needed, upload papers received at the counter into the folder, approve, reject, or refer it to another Unit, an academic department council or the FC; employees may submit on behalf of a student present.
- **STU-R27** `[DEFAULT]` An international student's enrollment is provisional until ministry approval is recorded; passport and residency expiry alert 60 days ahead.

### 8. Integrations and notifications
- **In**: nomination files by import (no live link assumed); medical fitness and excuse opinions (Medical Clinic); payments, relief decisions, `fees_due` holds (Financial Affairs); filed results (the read-only AcademicRecord, after Control's handover to the IT Unit), standing and graduation candidates (registration); solidarity outcomes (Youth Welfare); CouncilDecisions (councils).
- **Out**: enrolled lists per level and program to registration, Control (seat-number base, excuse outcomes, cheating records); holds to every Unit; graduates to the alumni unit; fee-assessment triggers to Financial Affairs; every event to the Person 360 timeline.
- **Catalog keys**: disciplinary hearings and decisions run as Sessions of the `student_disciplinary_board` council (Governance chapter), the Discipline Secretary acting as its secretary, and the DisciplinaryCase links to the resulting CouncilDecision. `graduation_certificate` and `file_withdrawal` belong to the `graduates_affairs` template and `residency_letter` to `international_students`; while those Units are merged or off (the default) `student_affairs` serves them (GOV-R14).
- **Control and Youth Welfare**: deprivation (حرمان) decisions of the Faculty Council are recorded here per student and course and sent to Control (CTL-R6). Youth Welfare's candidacy and solidarity checks receive only a yes/no answer about penalties, never the DisciplinaryCase.
- **Registration and advising**: the Registration Officer (موظف شباك التسجيل) of the registration chapter is a Member of this Unit; that chapter inserts an advisor-opinion step into `enrollment_suspension` and `program_change` before the Vice Dean.
- **Notifications** (in-app; SMS/e-mail configurable, no personal details): paper returned; missing-papers digest; appointment reminder; status decision; document ready; hold set or lifted; military alert; guardian notice of penalty; expiring documents.

### 9. Reports, KPIs and printable documents
KPIs: onboarding funnel; enrolled versus nominated; verification time; return rate by paper; desk minutes; originals held; military alerts.
Reports: counts by level, gender, nationality, status (annual statistics); suspension and excuse registers; transfers; issued documents; disciplinary register (`vault`; counts only for other roles).
Printables: استمارة بيانات الطالب وإقرار صحة البيانات، إيصال استلام أصول، إيصال تسليم أصول، إفادة قيد، بيان حالة، بيان درجات، شهادة تخرج مؤقتة، كارنيه الطالب، كشوف القيد، إخلاء طرف، محضر سحب ملف، خطاب تحويل وبيان محتويات الملف، كشف طلاب الفرقة النهائية لمنطقة التجنيد، إخطار منطقة التجنيد بترك الدراسة، كشف المؤجلين تجنيدياً، مذكرة عرض على مجلس الكلية، إخطار ولي الأمر بقرار تأديبي، خطاب إقامة.

### 10. Edge cases and acceptance criteria
- **STU-AC1** Given a coordination file of 500 rows, when confirmed, then 500 StudentFiles exist keyed by national ID, duplicates are flagged, and no name or total was typed.
- **STU-AC2** Given national ID 30701150101234, then birth date 15/01/2007, gender male and governorate Cairo are filled and locked.
- **STU-AC3** Given an Egyptian male aged 18 at cycle start, then the military-card item appears; given a female or international student, then no military item appears.
- **STU-AC4** Given every flag true except originals received, when the Head confirms the batch, then that student is skipped with the chip "أصول ناقصة".
- **STU-AC5** Given assisted registration, when saved, then fields carry the employee's name and enrollment stays blocked until the signed declaration is scanned.
- **STU-AC6** Given a `full_list` batch no longer containing a nominated student, when confirmed, then his file becomes `moved_out`, not deleted.
- **STU-AC7** Given two accepted excuses, when a third is filed, then it is never auto-rejected, the count shows as a flag and, with the setting on, the university-level step is added.
- **STU-AC8** Given a second failed year in one level, when rollover runs, then the AttemptsPolicy outcome is proposed and nothing changes until confirmed.
- **STU-AC9** Given `file_withdrawal`, then originals become `released` only after all clearance opinions are clear and a signature is captured.
- **STU-AC10** Given penalty 9 recorded as decided by a professor, then saving is refused and the competent authorities are named.
- **STU-AC11** Given a final-year student turning 28 in March, then the radar shows deferral continuing to the end of the academic year.
- **STU-AC12** Given an approved `transfer_out`, then the file is frozen and a 30-day task to notify the recruitment district is created.

### 11. Glossary
| Arabic | key | Meaning |
|---|---|---|
| مستجد | `fresh` | First time in the level |
| باقٍ للإعادة | `repeating` | Repeating the level |
| من الخارج | `external` | Sits exams only |
| تحويل / نقل قيد | `enrollment_transfer` | To a corresponding / non-corresponding faculty |
| تقليل الاغتراب | `proximity_transfer` | Central transfer nearer home |
| نموذج 2 جند / 6 جند / 7 جند | `military_forms` | Deferral form / service card / police-stamped substitute |

### 12. Assumptions to confirm with the faculty
1. The enrollment-conditions article number (commonly art. 75) and the post-2015 wording of art. 80 come from university publications, not the Official Gazette.
2. The coordination file layout is unknown; import uses column mapping, with no live link to any national system.
3. Copies, photo count and military-form details differ between faculties; the seed follows Ain Shams, Cairo and Capital University.
4. Who keeps the originals of equivalent certificates.
5. Defaults to confirm: university-level approval from the third excuse, the 2-day deadline, the 20% and 10% transfer caps, military education for females and its exemption list, fees, SLAs, loss report.
6. If the faculty runs credit hours, AttemptsPolicy and standing come from its bylaw and the registration module.
7. Activation by three known facts is acceptable; otherwise activation happens at the desk.
8. The QR is a verification aid; wet-ink signature and the Republic emblem seal remain required.

---

## B5 — Academic Departments, Course Registration, Academic Advising and the IT Unit (الأقسام العلمية — تسجيل المقررات — الإرشاد الأكاديمي — وحدة تكنولوجيا المعلومات)

### 1. Purpose and real-world context
Four linked areas of an undergraduate credit-hour faculty: the Academic Department (القسم العلمي, `academic_department`) with its Department Council (مجلس القسم, `department_council`); course registration (تسجيل المقررات); the Academic Advising Unit (وحدة الإرشاد الأكاديمي, `academic_advising`, under the Vice Dean for Education and Student Affairs); and the IT Unit (وحدة تكنولوجيا المعلومات, `it_unit`) as data custodian. Mark entry, exams and the student file belong to other chapters.

Legal frame: under Law 49/1972 the faculty council distributes lessons (art. 41(20)) and approves exam results (art. 41(21)); the department council proposes that distribution (art. 55); its head, one of the three most senior professors, serves three years renewable once (art. 56), supervises within both councils' policy (art. 58) and reports yearly (art. 59). Weekly teaching quotas come from the Executive Regulation, art. 279. Credit-hour rules live in each faculty's internal bylaw (اللائحة الداخلية); the Supreme Council of Universities (SCU) reference framework announced 1 April 2025 allows three study systems, department-plus-level course codes, pass/fail courses outside the GPA and one academic record per student.

Practice (Cairo, Alexandria, Mansoura, Assiut and other bylaws): every student gets an advisor; the advisor's opinion is advisory, yet registration is not confirmed without the advisor's approval; students register on a portal; the MIS "Ibn Al-Haytham" (ابن الهيثم) prints a form both sign. Pain points: approval is a signature after the fact; prerequisites and load caps are checked by eye; advisor loads are unbalanced; departments learn demand too late; results move between Control, IT and Student Affairs without a custody trail.

### 2. Signature ideas
- **One registration, two doors, one approver.** The student registers alone, or a Student Affairs employee registers for the student at the counter (شباك التسجيل); both doors write the same record, run the same checks and end in the advisor's queue.
- **Proposed plan first (الخطة المقترحة).** The system drafts each student's valid term plan; most students only confirm.
- **Clean / needs-a-look split.** Rule-clean submissions are approved in one click (اعتماد التسجيلات السليمة); advisors spend time only on exceptions.
- **Tick and distribute.** The admin ticks advisors from two lists; the system distributes students by department, with a general pool for students not yet in one. No student is ever without an advisor.
- **Explain every block.** Each refusal quotes the rule and the bylaw article in Arabic.
- **Demand before offering.** Departments see how many students are eligible for each course before opening sections.
- **Results vault (خزانة النتائج).** Control hands each approved result set to IT under a two-party record; IT files and publishes it but can never edit a mark.
- **Extend, never duplicate.** The existing timetable, courses, advisees, library and roadmap are inspected first, then extended (§8).

### 3. Roles and permissions
| Role | Can view | Can do | Delegable by unit head |
|---|---|---|---|
| Vice Dean for Education and Student Affairs (وكيل الكلية لشؤون التعليم والطلاب) | Everything here | Approve Bylaw parameters, Term calendar, advisor distribution, specialization results; decide load exceptions | Via Delegation |
| Advising Unit Head (مدير وحدة الإرشاد الأكاديمي) | All advisees, loads, risk board | Select advisors, run distribution and re-balance, decide advisor-change requests and appeals, act for a silent advisor | Distribution, reports |
| Advisor (المرشد الأكاديمي) | Own advisees' academic file | Approve, return or reject registrations and add/drop/withdrawal; give opinions; notes, sessions, referrals | Temporary cover to another advisor |
| Co-advisor (مرشد مساعد) | Advisees of the linked advisor | Sessions, notes, recommendation; no decision | — |
| Student | Own plan, record, requests | Register, what-if, apply, book a session | — |
| Registration Officer (موظف شباك التسجيل, Student Affairs member) | Students' registrations, Holds | Counter registration, bulk registration, print forms; never approves | By Student Affairs head |
| Department Head (configurable title) | Department data, council inbox | Offerings, group sizes, teaching assignments, department requests, send items to the council | Per permission to a coordinator |
| Course Coordinator (منسق المقرر) | Own courses | Section needs, course file | — |
| IT Unit Head, Data Custodian, member (مدير الوحدة / أمين البيانات / عضو) | Datasets held, audit log | Accounts, imports/exports, backups; the Data Custodian issues roster snapshots, receives and publishes result sets; no edit of marks or registration lines | Per permission; custody acts: Data Custodian or head |
| Control Head (رئيس الكنترول) | Own result sets | Hand over approved result sets; issue amendments | Per Control chapter |

### 4. Data entities and state machines
Reused without redefinition: `Hold` (حجب, shared engine; consumed only); `StudentFile`, `EnrollmentRecord` (`student_affairs`); `Session`, `AgendaItem`, `CouncilDecision` (councils); `CouncilMemo` (shared engine); `CourseFile` (`quality_assurance`); `ApprovalRecord`, `ExamSession` (`control`); the teaching-quota table and Section times, rooms and seat limits (`planning_timetabling`); Person 360.
- **Bylaw (اللائحة الدراسية)**: versioned parameter set per program and intake; a student is bound to one Bylaw. Holds system type (`credit_hours | ects | modified_semesters`), term lengths, graduation hours, level thresholds, load table, windows, grade scale, repeat and improvement limits, standing rules, specialization threshold; each parameter stores its article text. States: `draft → approved → active → retired`.
- **StudyPlan → PlanItem**: course, level, term, compulsory/elective, requirement group, prerequisites, co-requisites, minimum earned hours, pass/fail flag. Built on the existing course library and roadmap.
- **Term (الفصل الدراسي)**: type, dated windows, `registration_channel` (`student_and_counter` default | `student_only` | `counter_only`), optional priority windows by level. States: `planning → offerings_approved → registration_open → add_drop → in_progress → exams → results → closed`.
- **CourseOffering**: Term, course, owning department. States: `proposed → council_approved → published → closed`; any state before `closed` → `cancelled` (blocked while lines are enrolled). **Section (شعبة)**: type, expected group size, waitlist flag; its times, room and seat limit come from `planning_timetabling`.
- **TeachingAssignment (تكليف تدريسي)**: person, section, role, weekly hours. States: `proposed → department_recommended → faculty_approved → active → ended | replaced`; a council return sends it back to `proposed`.
- **Registration** (student × Term): lines, computed load, validation results, origin (`student | counter | bulk_cohort`). States: `draft (مسودة) → submitted (لدى المرشد) → approved (معتمد) → confirmed (مؤكَّد) → locked (مغلق)`; `submitted → returned (معاد للتعديل) | rejected (مرفوض) → draft`; unconfirmed at window close → `expired (لم يُسجَّل)`, reopened to `draft` only by an approved `late_registration`. `locked` starts when add/drop closes; later line changes happen only through request types. Line states: `pending → enrolled | waitlisted`; `waitlisted → enrolled | removed`; `enrolled → dropped | withdrawn (W) | incomplete (I) | completed`; `incomplete → completed`.
- **AdvisorPool** (academic year): selected persons, cap each, general-pool flag, options. States: `draft → confirmed → active → closed`. **AdvisingAssignment**: student, advisor, optional co-advisor, bucket, temporary flag, reason. States: `active → transferred | ended`.
- **AdvisingSession**: `requested → scheduled → held | missed | cancelled`, with notes. **RiskFlag** (colour, rule, date). **StandingRecord** per Term: term GPA, CGPA, earned hours, level, standing (`good | warning | dismissal_candidate`; the Arabic label of `warning` is configurable: إنذار أكاديمي / مراقبة أكاديمية).
- **SpecializationRound (التشعيب)**: eligible students, capacity and conditions per department, ranked preferences, results. States: `draft → open → closed → computed → council_approved → published`; `computed → closed` to re-run.
- **ResultSet (مجموعة نتائج معتمدة)**: ExamSession, control scope, version, rows (student, course, grade, points, status), row count, checksum, council decision reference. **CustodyTransfer (محضر تسليم وتسلم النتيجة)** (results only; unrelated to the Warehouses request type `custody_transfer` and its CustodyHandover): the two-party record of each handover — giver, receiver, counts, time. States: `prepared (مُعدّ) → handed (مُسلَّم) → received (مستلم) → filed (محفوظ بالسجل) → published (معلن)`; `handed → refused (مرفوض) → prepared`. **ResultAmendment**: reason, linked request or decision, old and new values; it produces the next ResultSet version, which supersedes the previous one once published.
- **AcademicRecord (السجل الأكاديمي)**: read-only per-student ledger of filed grades with version history; the source of transcripts, GPA and standing.
- **ImportJob / ExportJob**: `uploaded → dry_run → owner_confirmed → committed | discarded`. **AccountBatch**.

### 5. Services and request types
All run on the Unified Request Engine; "advisor" is the engine's relative handler.
Owning templates (REQ-R19): `academic_advising` owns `add_drop`, `course_withdrawal`, `late_registration`, `load_exception`, `grade_improvement`, `specialization_preferences`, `advisor_change` and `advisor_decision_appeal`; `academic_department` (the instance of the course's or the student's department) owns `prereq_override`, `course_equivalency`, `open_section` and `teaching_assignment_change`; `it_unit` owns `account_support`, `it_support`, `technical_data_fix` and `data_export`.

| Arabic name | Key | Who can apply | Documents | Workflow and approvers | Referral targets | SLA |
|---|---|---|---|---|---|---|
| حذف وإضافة مقرر | `add_drop` | UG student | — | Auto-check → advisor | — | 2 d |
| انسحاب من مقرر | `course_withdrawal` | UG student | — | Auto-check → advisor → line becomes W | Control (lists) | 3 d |
| تسجيل متأخر | `late_registration` | UG student | Excuse | Advisor opinion → Vice Dean; fee if configured | Financial Affairs | 3 d |
| استثناء العبء الدراسي | `load_exception` | UG student | — | Advisor opinion → Vice Dean | Faculty council if bylaw requires | 3 d |
| استثناء متطلب سابق | `prereq_override` | UG student | — | Advisor opinion → head of the course's department | Department Council | Next council |
| إعادة مقرر للتحسين | `grade_improvement` | UG student | — | Auto-check limits → advisor | — | 2 d |
| رغبات التخصص (التشعيب) | `specialization_preferences` | Eligible student | — | Collected in the round | Faculty council | Round |
| تغيير المرشد الأكاديمي | `advisor_change` | UG student | Reason | Advising Unit Head | — | 5 d |
| تظلم من قرار المرشد | `advisor_decision_appeal` | UG student | — | Advising Unit Head, final unless referred | Vice Dean | 2 d |
| معادلة مقررات | `course_equivalency` | Transfer student | Transcript, course descriptions | Department Head → Department Council | Faculty council | 30 d |
| فتح شعبة أو زيادة سعة | `open_section` | Student, advisor, coordinator | — | Department Head | `planning_timetabling` (time, room, seats) | 5 d |
| تعديل تكليف تدريسي | `teaching_assignment_change` | Teaching, assistant staff | Reason | Department Head | Department Council | Next council |
| طلب أو شكوى للقسم | — (the engine's `request_general` / `complaint_general` addressed to the department; no separate key) | Any | Optional | Department Head | Department Council, any Unit | 7 d |
| إنشاء أو استعادة حساب | `account_support` | Any | Identity proof | IT member | — | 1 d |
| دعم فني | `it_support` | Any | — | IT member | — | 2 d |
| تصحيح فني للبيانات | `technical_data_fix` | Unit heads | Evidence | Data-owner Unit approves → IT executes with a second confirmer; identity and account data only | — | 5 d |
| استخراج بيانات | `data_export` | Unit heads | Purpose | Data-owner Unit → IT | — | 3 d |

This chapter adds an advisor-opinion step to Student Affairs' `enrollment_suspension` and `program_change`. A Registration is its own entity, shown on the engine's tracking timeline.

### 6. Screens
1. **Student › التسجيل** (three-step wizard): ① proposed plan as cards with a load meter (min–max) and Holds on top; ② adjust — add from the "available to me" list, choose sections on a week grid, clashes in red with the rule; ③ review and send to the advisor; then a tracking timeline. Empty: "لم يُفتح باب التسجيل بعد — يبدأ في {date}". Error: one sentence per failed rule plus its article.
2. **Student › خريطة تقدّمي / ماذا لو**: the existing roadmap coloured per student — passed, current, available, locked (naming the missing prerequisite); side panel with earned hours, level, CGPA, standing. What-if (ماذا لو) tries courses and expected grades and never saves. Empty: "لم تُربط خطتك الدراسية بعد".
3. **Advisor › طلابي** (extends the existing advisees page): three tiles — "سليمة (n)" with bulk approve, "تحتاج مراجعة (n)", "لم يسجلوا (n)"; table with traffic light, CGPA, load, level; a row opens the advising file with tabs الملخص، الخريطة، التسجيل، الجلسات والملاحظات، الطلبات. Actions: اعتماد، إعادة للتعديل، رفض (reason mandatory), إحالة. Empty: "لا توجد تسجيلات بانتظارك".
4. **Advising Unit › اختيار المرشدين وتوزيع الطلاب** (wizard): ① two lists — أعضاء هيئة التدريس and الهيئة المعاونة — grouped by department, one large switch per person (مرشد / ليس مرشداً), "select whole department", search, last year's choices pre-ticked, people on long leave greyed with the reason; ② options: cap, general-pool advisors, keep existing pairs; ③ preview bars per advisor and an unassigned counter that must reach zero, with one-click fixes (raise cap to n, add advisors, spread the excess evenly). Further tabs: التوازن، الطلاب المعرّضون للتعثر، التقارير.
5. **Student Affairs › شباك التسجيل**: search student → the same wizard with reason chips and the tick "وقّع الطالب على الاستمارة"; print form; tile "تسجيل جماعي". A blocking Hold shows its chip and owning Unit instead of the wizard.
6. **Department workspace** (tiles): البرامج والخطط · المقررات المطروحة (board per level showing the eligible-student count; "open section") · التكليفات والأنصبة (matrix staff × sections with load bars) · ملفات المقررات (status chips linking to Quality) · مجلس القسم (council inbox وارد المجلس, sessions, decisions) · الطلبات · أعضاء القسم. Empty board: "لم تُطرح مقررات لهذا الفصل بعد".
7. **Specialization round** (wizard): capacities and conditions → open preferences → preview allocation → council decision → publish. Empty: "لا يوجد طلاب مستحقون للتشعيب".
8. **IT Unit** (tiles): الحسابات · خزانة النتائج (grid Term × level/program with chips لم يُسلَّم / مُسلَّم / مستلم / محفوظ بالسجل / معلن / معدَّل; buttons استلام and إعلان) · بيانات الطلاب والتسجيل (read-only browser with data-health checks) · الاستيراد والتصدير (template, dry-run report, owner confirmation, commit) · سجل الإجراءات · النسخ الاحتياطية · الدعم الفني. Error on receipt: "عدد السجلات لا يطابق المحضر".

### 7. Business rules
- REG-R1 `[LAW]` Teaching assignments are proposed by the Department Council and decided by the faculty council (Law 49/1972 art. 55, art. 41(20)); an assignment reaches the existing timetable only at `faculty_approved`.
- REG-R2 `[LAW]` A ResultSet can be `handed` only when Control's ApprovalRecord for the faculty council exists (art. 41(21)).
- REG-R3 `[LAW]` Matters listed in art. 55 are sent as AgendaItems to the Department Council; the head decides alone only what lies inside the councils' policy (art. 58). Referrals from any Unit to the Department Council land in its inbox (وارد المجلس) and close only with a recorded Decision returned to the request.
- REG-R4 `[LAW]` The head's statutory post is رئيس مجلس القسم for three years, renewable once (art. 56); the displayed title uses the Unit's `head_title_label` (رئيس قسم / مشرف / مدير). The system warns 60 days before term end and reminds the head of the annual report (art. 59).
- REG-R5 `[LAW]` Load bars compare assigned weekly hours with the single quota table owned by `planning_timetabling` (FAC-R3; Executive Regulation art. 279: 8/10/12/14 hours by rank); this module defines none. Excess is flagged, not blocked.
- REG-R6 `[DEFAULT]` Two 15-week regular terms plus an optional 8-week summer; a summer offering under 10 students is flagged for a cancel decision.
- REG-R7 `[DEFAULT]` Minimum load 12 (waived for graduating students); maximum by CGPA: ≥3.0 → 21; 2.0–<3.0 → 18; 1.0–<2.0 → 15; <1.0 → 12; first term 18; summer 9.
- REG-R8 `[DEFAULT]` A course is registrable only when its prerequisites are passed, its co-requisites are passed or co-registered, and it is not already passed (except `grade_improvement`).
- REG-R9 `[DEFAULT]` Add/drop until the end of week 2 (week 1 in summer); withdrawal with W until the end of week 8 (week 4 in summer; observed range 7–12); withdrawal may not push load below the minimum.
- REG-R10 `[DEFAULT]` When an exam excuse is accepted and coursework is ≥60%, the line becomes `incomplete` until Control files the completion.
- REG-R11 `[DEFAULT]` A failed compulsory course must be repeated; improvement only while CGPA <2.0, at most 4 passed courses.
- REG-R12 `[DEFAULT]` Standing `warning` when CGPA <2.0 at the end of a regular term other than the first; warned students are capped at 12 hours; after 4 consecutive such terms (observed 3–6) the student becomes `dismissal_candidate`, which only raises a Student Affairs status proposal, never a dismissal.
- REG-R13 `[DESIGN]` This module schedules nothing: it sends `planning_timetabling` the group sizes per offering (eligible, then registered counts) and receives Section times, rooms and seat limits.
- REG-R14 `[DEFAULT]` Specialization opens at the Bylaw threshold (seed: level-3 earned hours; observed 67 and 72). Department councils propose capacities and conditions. Allocation: rank by CGPA (optionally weighted with qualifying-course grades); in rank order each student gets the highest preference with a free seat whose conditions the student meets; ties by earned hours, then qualifying-course points, then a Vice Dean decision. Students without preferences are placed last. The round cannot be approved while an eligible student is unplaced, nor published without a faculty-council Decision. Later changes use `program_change`.
- REG-R15 `[DEFAULT]` Advisor cap 30 students; fee gate `before_confirm` (alternative `before_submit`); advisor decision time 2 working days.
- REG-R16 `[DEFAULT]` Assistant staff ticked as advisors act as full advisors; setting `co_advisor` instead links each to a teaching-staff advisor who decides.
- REG-R17 `[DESIGN]` Every enrolled undergraduate has exactly one active AdvisingAssignment. A newly enrolled student goes at once to the bucket's least-loaded advisor; if all are at cap the assignment is still made, flagged over-cap, and the Advising Unit Head is notified.
- REG-R18 `[DESIGN]` Distribution is deterministic. Bucket = the student's academic department, or the general pool (غير مشعَّبين) for students not yet in one; department buckets run first. Existing pairs are kept when the option is on; each remaining student, in order of level, CGPA band and student code, goes to the bucket's advisor with the lowest current load (ties by name), never above cap. General-pool advisors default to all selected advisors.
- REG-R19 `[DESIGN]` A distribution cannot be confirmed while any student is unassigned.
- REG-R20 `[DESIGN]` When specialization results are published the student moves to an advisor of the new department (unless `keep_advisor` is on). When an advisor leaves, takes long leave or is unticked, only that advisor's students are redistributed; meanwhile the Advising Unit Head is their temporary advisor. Every move records a reason and notifies student and advisors.
- REG-R21 `[DESIGN]` Proposed plan order: failed compulsory courses offered this Term; then compulsory PlanItems of the lowest level and term; then electives, up to the smaller of the allowed maximum and the plan's nominal load; sections are clash-free, preferring the most free seats.
- REG-R22 `[DESIGN]` Every submission runs the same validations: window, Holds, REG-R7, REG-R8, clashes, capacity, repeat limits; each failure shows its rule and article.
- REG-R23 `[DESIGN]` A registration is "clean" when all validations pass without an exception request, no Hold blocks it, standing is `good`, and its lines are a subset of the proposed plan. Only these are bulk-approvable.
- REG-R24 `[DESIGN]` No Registration becomes `confirmed` without an advisor decision. The advisor may approve, return or reject (reason mandatory) but cannot bypass a bylaw rule; a bypass needs the matching request type. A rule-valid choice the advisor merely advises against may be approved with reservation (اعتماد مع تحفظ).
- REG-R25 `[DESIGN]` A submission undecided past the configured time escalates to the Advising Unit Head, who decides or reassigns.
- REG-R26 `[DESIGN]` Counter registration requires a reason and the signed-form tick, records the officer, notifies the student and enters the advisor queue; `registration_channel` may close either door for a Term. Bulk registration (new students' first term, or any cohort under a `modified_semesters` Bylaw) applies the fixed plan with sections balanced evenly.
- REG-R27 `[DESIGN]` Seats are reserved at submission and released on rejection or expiry; `approved` becomes `confirmed` automatically when no Hold blocks; full sections offer an ordered waitlist with time-limited offers.
- REG-R28 `[DESIGN]` Custody: marks belong to Control (inside Monitoring & Review) until council approval. Control hands the approved ResultSet; IT verifies row count and checksum and receives or refuses; on receipt the set is filed in the AcademicRecord — a read-only record for Student Affairs and IT — and GPA, level and standing are recomputed with the same Bylaw computation Control used for the ResultBook (CTL-R17). IT schedules publication; students flagged `result_withheld` see nothing. IT answers for the vault's order: one current ResultSet version per ExamSession and control scope, with missing handovers listed.
- REG-R29 `[DESIGN]` No role can edit a filed grade. A correction exists only as a Control ResultAmendment producing a new version through a new transfer; old values stay in history.
- REG-R30 `[DESIGN]` IT holds the student and course-registration datasets as custodian: it runs accounts, imports, exports, backups and integrity checks, but cannot create or change a registration line. Imports take effect only after the owning Unit confirms the dry run (results: Control; students and registrations: Student Affairs). When add/drop closes the Data Custodian issues Control's RosterSnapshot (كشف القيد المعتمد) from confirmed registrations.
- REG-R31 `[DESIGN]` Personal-data exports carry requester and purpose; every custody, import, export and publication action is audited.
- REG-R32 `[DESIGN]` Risk colours: red = standing other than `good`, or ≥2 failed courses last term; amber = CGPA within 0.3 above the warning threshold, behind plan pace, or unregistered 3 days before closing; else green.
- REG-R33 `[DEFAULT]` Graduation audit: all requirement groups complete, CGPA ≥2.0, training and project passed; qualifying students are listed as graduation candidates (مرشحون للتخرج) for Student Affairs.
- REG-R34 `[DEFAULT]` Per SCU's framework a course code has a department part and a level part; pass/fail courses are excluded from GPA; a change to an offering's grade distribution needs a council Decision dated before Term start.

### 8. Integrations and notifications
**Inspect-first contract.** Before building, inspect the existing instructor timetable, "courses I teach", "students I advise", course library, roadmap and Monitoring & Review (الرصد والمراجعة); map their entities to this chapter and extend them; never create a second timetable, advisee relation, course catalog or marks store. The advisees page becomes screen 3 and reads AdvisingAssignment; "courses I teach" gains class lists and waitlists; the timetable reads approved TeachingAssignments and the Section times set by `planning_timetabling`; the roadmap gains per-student states.

In: enrolled students and program/track (`student_affairs`); Holds (shared engine); fee status (`financial_affairs`); ranks and leave (Staff Affairs); Section times, rooms, seat limits and the quota table (`planning_timetabling`); approved ResultSets and amendments (`control`); council Decisions. Out: group sizes (`planning_timetabling`); class lists (instructors); RosterSnapshot (`control`, exams unit); examiners' committee proposals (`control`); standing, graduation candidates and dismissal proposals (`student_affairs`); AgendaItems (councils); course files (`quality_assurance`); AcademicRecord, read-only (Person 360, Student Affairs transcripts). Control's stages `handed_to_it` and `published` follow this module's transfer events.
Postgraduate programmes in `credit_hours` mode reuse Bylaw, Term, CourseOffering, Section and Registration unchanged, with the main supervisor (the department head until one is appointed) in the advisor's place; their rosters and results take the same RosterSnapshot and ResultSet path to and from the postgraduate Control. The IT Unit sets its ClearanceLine in Staff Affairs' `clearance` by a manual tick.

Notifications: window opening and closing; plan ready; returned, rejected, approved, confirmed; Hold placed or lifted; waitlist seat; advisor assigned or changed; warning issued; nudges (not registered, below minimum); handover awaiting receipt; results published; amendment filed.

### 9. Reports, KPIs and printable documents
KPIs: % registered per day; % clean approvals; advisor decision time; advisees per advisor (min/median/max); students without advisor (must be 0); at-risk count by level; handovers received within one day.

Documents: استمارة تسجيل المقررات · استمارة الحذف والإضافة · استمارة الانسحاب من مقرر · بيان توزيع الطلاب على المرشدين الأكاديميين · بطاقة الطالب الإرشادية · تقرير المرشد الأكاديمي الفصلي · إخطار إنذار أكاديمي · كشف رغبات ونتيجة التخصص · كشوف الشعب · جدول توزيع المقررات على أعضاء هيئة التدريس والهيئة المعاونة · بيان الأعباء التدريسية والساعات الزائدة (the `planning_timetabling` statement of FAC-R3; not a second document) · مذكرة للعرض على مجلس القسم · التقرير السنوي لرئيس مجلس القسم · محضر تسليم وتسلم النتيجة.

### 10. Edge cases and acceptance criteria
- REG-AC1 Given CGPA 1.8 (cap 15), when the student adds a 16th hour, then it is refused with rule and article shown.
- REG-AC2 Given 40 submissions, 31 clean, when the advisor presses bulk approve, then exactly 31 become `approved`; 9 stay under "تحتاج مراجعة".
- REG-AC3 Given an approved registration under a fee Hold, when the Hold is lifted, then the registration becomes `confirmed` automatically.
- REG-AC4 Given 300 students in one bucket, 10 advisors, cap 25, when distribution is previewed, then 250 are assigned, the counter shows 50 and confirm is disabled; after "spread the excess evenly", each advisor has 30 and confirm is enabled.
- REG-AC5 Given equal caps and no existing pairs, when distribution runs twice, then results are identical and bucket loads differ by at most 1.
- REG-AC6 Given a student with no department, when distribution runs, then the student is assigned to a general-pool advisor.
- REG-AC7 Given a student enrolled mid-term while all advisors are at cap, then the student has an advisor once enrollment is recorded and the Advising Unit Head is notified.
- REG-AC8 Given specialization results published, then each placed student's advisor belongs to the new department, unless `keep_advisor` is on.
- REG-AC9 Given two departments with 2 seats each and five students, when allocation is computed, then students are served in CGPA order, the fifth is listed as unplaced and approval is disabled.
- REG-AC10 Given a counter registration lacking the reason or the signed-form tick, when the officer saves, then saving is refused; once saved correctly, only the advisor sees the approve action.
- REG-AC11 Given an advisor rejects, then the student sees the reason, seats are released, and editing or appeal is offered.
- REG-AC12 Given no council ApprovalRecord, when Control presses hand over, then it is refused, naming the missing step.
- REG-AC13 Given a handed ResultSet whose row count differs from the record, when IT presses receive, then receipt is refused and Control notified.
- REG-AC14 Given an IT member opens a filed grade or registration line, then no edit control exists.
- REG-AC15 Given a ResultAmendment turns a passed prerequisite into a fail, then the record shows version 2 with the old value, GPA and standing are recomputed, and the dependent line is flagged to student and advisor.
- REG-AC16 Given a professor (quota 8) assigned 10 weekly hours, then the load bar shows 2 excess hours and the assignment is not blocked.
- REG-AC17 Given the head title is set to "مشرف", then every screen and document shows it while council documents keep "رئيس مجلس القسم".
- REG-AC18 Given two students bound to different Bylaw versions, when the same rule is evaluated, then each gets their own Bylaw's parameters.
- REG-AC19 Given an instructor opens the existing advisees page, then it lists exactly the students with an active AdvisingAssignment to that instructor, and no second advisee list exists.

### 11. Glossary
المرشد الأكاديمي → `advisor` → reviews and decides a student's registration · مرشد مساعد → `co_advisor` → prepares without deciding · الطلاب غير المشعَّبين → `general_pool` → students not yet in a department · تسجيل المقررات → `registration` → a student's courses for one Term · شباك التسجيل → `counter` → employee registers for the student · الخطة المقترحة → `proposed_plan` → system-drafted valid plan · العبء الدراسي → `credit_load` → registered hours in a Term · المتطلب السابق → `prerequisite` · الشعبة → `section` · الحذف والإضافة → `add_drop` · الانسحاب → `withdrawal` · غير مكتمل → `incomplete` · المعدل التراكمي → `cgpa` · الإنذار الأكاديمي → `warning` · التشعيب → `specialization_round` → allocating students to departments · المقررات المطروحة → `course_offerings` · التكليف التدريسي → `teaching_assignment` · النصاب التدريسي → `teaching_quota` → weekly hours owed by rank (FAC-R3) · مجلس القسم → `department_council` · خزانة النتائج → `results_vault` → IT store of approved result sets · محضر تسليم وتسلم النتيجة → `result_custody_transfer` · السجل الأكاديمي → `academic_record`.

### 12. Assumptions to confirm with the faculty
- The SCU framework is known only from the ministry's 1 April 2025 statement, without numeric limits.
- No Egyptian norm for students per advisor exists (NAQAAE's 2015 standards give none); cap 30 is ours.
- Whether assistant staff may decide alone (REG-R16): Fayoum University's 2025 advising regulation allows it; Assiut and Kafr El-Sheikh bylaws name teaching staff.
- Values in REG-R6 to REG-R15 must be replaced by the faculty's own bylaw (Menoufia and Helwan computing bylaws were not retrievable).
- Whether advisors may reject a rule-valid plan or only record a reservation; who may be a general-pool advisor.
- Who publishes results: the model assumes IT publishes and Student Affairs reads; whether the department or `planning_timetabling` keys teaching assignments.
- Ibn Al-Haytham exchange is assumed to use spreadsheet templates.
- The owner named IT as responsible for students' data and course registration; the model makes IT the data custodian (accounts, imports, filing and publishing results) and leaves counter registration to Student Affairs' Registration Officer. Confirm, or give IT members the Registration Officer role.

---

## B6 — Examination Controls and Examinations Management (الكنترول — الامتحانات والورقة الامتحانية)

### 1. Purpose and real-world context
Two Unit templates. **Control** (الكنترول; Unit kind `control`, one or many per faculty) receives answer booklets, anonymises them, tracks grading, supervises mark entry and review, applies mercy rules, prepares the result for approval, hands it to the IT Unit and handles re-tally grievances. The **Examinations Unit** (شؤون الامتحانات; kind `special_unit`, key `examinations`, under the Vice Dean for Education and Student Affairs) runs the timetable, halls, seat numbers, invigilation, the exam paper (الورقة الامتحانية), paper, bubble-sheet (بابل شيت) and electronic exams, and exam-day incidents.

Legal basis: Law 49/1972 art. 41(21) (the faculty council sets timetables, distributes exam work, forms committees, approves results), art. 55(9) (department councils propose) and arts. 183–184 (student discipline, appeal); Executive Regulation (Presidential Decree 809/1975) arts. 69–73, 80, 83–84 (deprivation, examiners' committees, controls, results, absence), 124–129 (discipline, cheating) and 285–298 (exam assignments, remuneration). The relatives rule, mercy rules, grievance windows and fees, retention and invigilation ratios come from university and faculty council decisions and control guides, so they ship as editable configuration. NAQAAE institutional Standard 8 expects secure paper handling, fair marking, accurate recording, retrievable results and published grievance rules.

Pain points: paper receipts; secret-number keys on paper; hand-typed statistics; manual mercy; rota disputes; nobody can show who may review which sheet; results re-keyed into the university MIS; no live view of each course. Year-based (فرق) and credit-hour systems are Bylaw profiles, not separate modules.

### 2. Signature ideas
- **Coverage map (خريطة التغطية):** every level, program or department is served by exactly one control; gaps and overlaps show at once.
- **"Who reviews what" grid (من يراجع ماذا):** one members × courses grid is both the distribution of work and the exact review permission; Monitoring & Review enforces it.
- **War-room board (غرفة العمليات):** the UX chapter's Stage belt (سير الكنترول) summarising courses per stage, above a table with one row per course, seven lamps with counts and deadline clocks.
- **Digital sealed envelope (المظروف المختوم):** QR label; giver and receiver both confirm every handover; the chain is append-only.
- **Two-key vault (خزينة الأرقام السرية):** identities reappear only when two members open it.
- **Mercy simulator (محاكي الرأفة):** before/after counts for the approved rule set; raw marks are never overwritten.
- **Signed handoff (محضر تسليم وتسلم النتيجة):** Control never publishes; the IT Unit receives, recounts, files and publishes.
- **Fair rota (عدالة التوزيع):** points-based invigilation with a visible fairness meter.

### 3. Roles and permissions
| Role | Can view | Can do | Delegable by unit head |
|---|---|---|---|
| Dean (العميد، رئيس عام الامتحانات) | Everything | Issue formation decision, sign results, choose examiners in urgency | By Delegation |
| Vice Dean for Education and Student Affairs (المشرف العام على الكنترولات) | All controls, Examinations Unit | Approve timetable and rota, reopen after book signature, sign results | By Delegation |
| Control Head (رئيس الكنترول) | Own control; identities only after vault opening | Plan, presence days, work grid, vault opening with a second member, mercy, book signature, handoff | Custody receipt, check-in, grading reminders; never vault, signature, grid approval or mercy |
| Control Member (عضو الكنترول) | Only courses and duties assigned in the grid | Custody, secret numbering, assigned entry or review, statistics | — |
| Control Clerk (موظف الكنترول) | Envelopes and counts; no marks or identities | Scan, print, archive | — |
| Examiner / Grader (عضو لجنة الامتحان / المصحح) | Own paper; own batches by secret number | Deliver paper and model answer, return batches, submit component sheets | — |
| Examinations Unit Head (منسق الامتحانات) | Timetable, halls, rota, paper status, incidents | Timetable, seating, rota, paper desk, e-exam desk | All except publishing |
| Committee Head / Supervisor / Observer (رئيس اللجنة / المراقب / الملاحظ) | Own duties, hall lists | Attendance, incident, cheating report | — |
| Paper Reviewer (unit `measurement_evaluation`) | Paper checklist, blueprint; no marks | Score the checklist | — |
| Data Custodian, IT Unit (أمين البيانات، `it_unit`) | Rosters, handoffs; marks read-only | Issue roster snapshot, receive or refuse handoff, file, publish | Inside IT Unit |
| Student | Own timetable, hall, seat, published result, requests | Apply | — |

A person with an active ConflictDeclaration for a cohort is blocked from every role touching it.

### 4. Data entities and state machines
- **ExamSession (الدور الامتحاني):** academic year, term, type (`first_term|second_term|summer|resit`), Bylaw profile, key dates. `planning (تخطيط) → timetable_published (جدول معلن) → running (جارٍ) → results_in_progress (إعداد النتائج) → approved (معتمد) → published (معلن) → closed (مغلق)`; `timetable_published → planning` before the first exam, with a reason.
- **Control** = Unit(kind=`control`) + **ControlScope** (per ExamSession, pre-filled from the level, programme or department the Governance chapter binds to the Unit, which is only this default): session, type (`level|department|cumulative|circulation|summer|postgraduate`), covered levels, programs, departments.
- **ControlMembership** (an extension of the Governance chapter's UnitMembership and head PositionAssignment for a Control Unit, never a second member list): person, role (head, member, clerk), formation decision number and date, active dates. **ConflictDeclaration (إقرار الأقارب):** person, session, "none" or student, relation, degree; `active (سارٍ) → expired (منتهٍ)`.
- **ControlPlan (خطة الكنترول):** milestones from paper delivery to handoff, each with owner and due date; `draft (مسودة) → approved (معتمدة) → closed (مغلقة)`.
- **PresenceRoster (جدول أيام التواجد):** member, date, shift, check-in time; `planned (مقرر) → attended (حضر) | absent (غاب) | swapped (بُدّل)`.
- **WorkAssignment (توزيع العمل):** member, course offering, component (written, year-work, practical, oral, all), duty (`custody|secret_numbering|entry|review_1|review_2|statistics|retally`). Entry and review rows form the member's **review scope**. The grid is `draft (مسودة) → approved (معتمد) → pushed (مُفعّل)`; any edit returns it to `draft`.
- **Envelope (مظروف):** QR code, course, seating committee, kind (papers, booklets, component sheets, OMR sheets), expected count; `sealed (مختوم) → in_transit (في الطريق) → received (مستلم) → opened (مفتوح) → resealed (أعيد ختمه) → archived (محفوظ) → disposed (أُعدم)`; `resealed → in_transit` may repeat. **CustodyEvent:** from, to, count given, count confirmed, time, note; append-only.
- **SecretNumberMap:** per course; `generated (مُولَّد) → applied (مُلصق) → sealed (مختوم) → opened_by_two (مفتوح) → archived (محفوظ)`; `generated → void (ملغى)`.
- **GradingBatch (دفعة تصحيح):** envelope, graders per question, due date; `issued (مُسلَّمة) → acknowledged (مستلمة) → returned (مُعادة) → checked (مُراجَعة)`; `returned → returned_for_completion (لاستكمال التصحيح) → acknowledged`.
- **ComponentSheetReceipt:** course, component, signatures of examiners and department head; `awaited (منتظر) → received (مستلم) → accepted (مقبول)`; holds no marks.
- **StudentExamStatus** per course, from the seating committee's attendance sheet or a decision reference: `present (حاضر) | absent (غائب) | absent_excused (غائب بعذر مقبول) | deprived (محروم) | cheating (محضر غش) | incomplete (غير مكتمل) | withdrawn (منسحب)`.
- **CheatingReport (محضر غش):** hall, time, description, seized items, student statement, signatures; `drafted (مسودة) → signed (موقَّع) → sent_to_dean (لدى العميد) → referred_to_discipline (محال للتأديب) → decision_recorded (صدر القرار)`; `sent_to_dean → closed_without_referral (حُفظ)` with a reason.
- **MercyRuleSet:** version, council decision reference, parameters (CTL-R21). **MercyApplication:** student, course, marks added, clause.
- **CourseResultPipeline** per course: `awaiting_exam (في الانتظار) → received (استلام) → secret_numbered (ترقيم سري) → grading (تصحيح) → entry (رصد) → review (مراجعة) → reconciled (مطابقة) → mercy_applied (رأفة) → book_signed (توقيع) → examiners_committee (لجنة الممتحنين) → council_approved (اعتماد) → handed_to_it (تسليم) → published (إعلان) → archived (أرشفة)`. Return to `entry` or `review` only by reopen (CTL-R20). Machine-scored exams skip `secret_numbered` and `grading`.
- **ResultBook (كتاب النتيجة):** course or cohort, version, statistics, each student's overall outcome, signatures. **ApprovalRecord:** signatory, Position, decision number, date.
- **RosterSnapshot (كشف القيد المعتمد):** session, version, students × registered course offerings, frozen from Student Affairs and registration lists and issued by the Data Custodian; the Examinations Unit generates seat numbers (أرقام الجلوس) on it once. **RosterAmendment:** change, reason, Student Affairs signature.
- **ResultSet (مجموعة نتائج معتمدة)**, **CustodyTransfer (محضر تسليم وتسلم النتيجة)** and **ResultAmendment** are defined in the registration and IT chapter and reused, never duplicated. Control prepares the ResultSet from the signed book version; the transfer (the handoff) is `prepared (مُعدّ) → handed (مُسلَّم) → received (مستلم) → filed (محفوظ بالسجل) → published (معلن)`; `handed → refused (مرفوض) → prepared`.
- **ArchiveRecord:** location, retain-until, disposal minutes.
- Examinations Unit: **ExamTimetable** (`draft (مسودة) → preliminary (مبدئي) → final (نهائي) ⇄ amended (معدّل)`); **ExamSlot** (date, period, course, mode `paper|omr|electronic|oral_practical`, duration); **Hall** (a room owned by `spaces_labs`, read with its exam capacity, devices and accessibility); **SeatingCommittee (لجنة امتحانية)** (hall, slot, seat range); **SeatAssignment**; **InvigilationDuty** (role, points; `proposed (مقترح) → published (معلن) → confirmed (مؤكد) → attended (حضر) | absent (غاب)`; `published → swap_requested (طلب تبديل) → published`); **ExamPaper** (exam committee, blueprint, checklist score, model-answer flag, envelope or file fingerprint; `assigned (تكليف) → drafting (إعداد) → under_review (مراجعة) ⇄ returned (مُعادة) → approved (معتمدة) → sealed (مختومة) → printed (مطبوعة) | loaded (محمّلة) → delivered (مسلّمة) → sat (أُديت)`); **ElectronicSitting** (labs, shifts, readiness checklist, technical supervisor, result file); **OmrBatch** (`scanned (ممسوح) → scored (مصحَّح) → exceptions_resolved (مكتمل)`); **Accommodation** (approved arrangements received: extra time, scribe, format, room; `received (واردة) → scheduled (مجدولة) → delivered (نُفّذت)`); **ExamIncident (واقعة)** (`open (مفتوحة) → closed (مغلقة)`; distinct from the crisis unit's Incident).

### 5. Services and request types
All run on the Unified Request Engine. `exam_excuse` (Student Affairs, medical opinion by `medical_clinic`) and `exam_accommodation` (`disability_support`) are owned elsewhere: Control receives only the excuse outcome, the Examinations Unit only the approved arrangements, never the diagnosis.

| Arabic name | Key | Who can apply | Required documents | Workflow and approvers | Referral targets | Default SLA |
|---|---|---|---|---|---|---|
| التماس إعادة رصد الدرجات | `result_grievance` | Student, within the window | — (the fee is an engine FeeHook due on submission; no receipt is uploaded) | Fee paid or exempt signal → Control Head assigns two members → re-tally → Vice Dean → Dean; a changed result → faculty council → new handoff | Faculty council, `it_unit`, `financial_affairs` (refund) | 7 working days after the window closes |
| طلب تصحيح خطأ مادي في نتيجة معتمدة | `post_approval_correction` | Control Head, examiner | Evidence | Control Head → Vice Dean → Dean → faculty council → ResultAmendment and new handoff | Faculty council, `it_unit` | 7 days |
| إقرار الأقارب | `conflict_declaration` | Teaching and assistant staff, employees | — | Automatic block; Dean notified | — | Immediate |
| طلب لجنة خاصة | `special_committee` | Student with a temporary condition | Medical report | `medical_clinic` opinion → Examinations Unit Head → Vice Dean | `medical_clinic`, `disability_support` | 3 days |
| اعتذار أو تبديل ملاحظة | `invigilation_swap` | Staff, employees | Reason | Automatic when the partner accepts; otherwise Examinations Unit Head | — | 1 day |
| شكوى تعارض في جدول الامتحانات | `timetable_clash` | Student | — | Examinations Unit Head | Academic department | 2 days |
| شكوى من الورقة الامتحانية | `paper_complaint` | Student, within 2 days of the exam | — | Examinations Unit Head → course exam committee → department council | Faculty council | 5 days |

### 6. Screens
Both units keep the fixed skeleton; Regulation & Guide is seeded with a control guide outline (دليل أعمال الكنترول) and exam instructions (تعليمات الامتحانات).
1. **Controls setup wizard (إعداد الكنترولات)**, org admin; it creates Control Units from the Governance catalog's `control` template (GOV-R24) and is reopened for each ExamSession. Steps: (1) number of controls and each one's type; (2) tick the levels, programs or departments each serves on the coverage map; (3) head and members; (4) declarations; (5) print the formation decision. Error: an uncovered or double-covered cohort blocks finishing.
2. **Control home:** tiles — غرفة العمليات، الخطة والجدول الزمني، أيام التواجد، توزيع العمل، المظاريف، الأرقام السرية، التصحيح، الرصد والمراجعة، الرأفة، كتاب النتيجة، التسليم، التظلمات، الأرشيف. The thirteen tiles sit in three titled bands in this order — «الإعداد» (الخطة والجدول الزمني، أيام التواجد، توزيع العمل), «أعمال الكنترول» (غرفة العمليات، المظاريف، الأرقام السرية، التصحيح، الرصد والمراجعة), «النتيجة» (الرأفة، كتاب النتيجة، التسليم، التظلمات، الأرشيف) — so a member never faces thirteen boxes at once.
3. **Plan and schedule (الخطة والجدول الزمني):** milestone timeline; change a date in its date field (no dragging, UX-R52); late items red. Empty: "يمكن البدء من الخطة النموذجية".
4. **Presence days (أيام التواجد):** members × days grid; tap toggles a shift; warns when a day has fewer than two members; check-in button.
5. **Work grid (توزيع العمل):** members × courses; each cell offers رصد، مراجعة أولى، مراجعة ثانية، لا شيء; invalid cells are disabled with the reason; "اعتماد وتفعيل" pushes to Monitoring & Review.
6. **War-room board (غرفة العمليات):** courses × lamps استلام، ترقيم سري، تصحيح، رصد، مراجعة، اعتماد، تسليم; amber two days before a deadline, red when late. Empty: "لم يُستلم أي مظروف بعد".
7. **Custody (المظاريف):** scan or type the code → big buttons تسليم / استلام → confirm count; a mismatch demands a note.
8. **Secret numbers (الأرقام السرية):** generate → print stickers → mark applied → seal; "فتح الخزينة" needs a second member's own confirmation.
9. **Grading tracker (التصحيح):** batches per grader, due dates, "أُعيدت لاستكمال التصحيح"; a second tab lists component sheets, missing ones highlighted.
10. **Mercy simulator (الرأفة):** choose rule set → before/after table → apply → printable statement. Disabled with "برجاء إدخال قرار المجلس أولاً" until a rule set exists.
11. **Result book (كتاب النتيجة):** drawn with the existing statistics-book component (UX-R43); the cover shows the pass rate; inside: distribution, status counts, mercy effect, signatures, approval timeline.
12. **Handoff (التسليم):** checklist (signatures, council decision, counts) → "تسليم إلى وحدة تكنولوجيا المعلومات"; shows the custodian's receipt or refusal.
13. **Examinations Unit home:** tiles — جدول الامتحانات، اللجان وأرقام الجلوس، الملاحظة والمراقبة، الورقة الامتحانية، الامتحانات الإلكترونية، يوم الامتحان.
14. **Timetable (جدول الامتحانات):** calendar grid; move a course to a slot (drag is optional; the menu action «نقل إلى…» always exists, UX-R52); clash badges; "اقتراح تلقائي"; publish preliminary or final.
15. **Seating wizard (اللجان وأرقام الجلوس):** pick slot → distribute by seat number using exam capacity → committee lists, door lists, seat stickers.
16. **Rota (الملاحظة والمراقبة):** generate; fairness meter per person; swaps; exam-day check-in.
17. **Paper desk (الورقة الامتحانية):** per-course checklist: committee named, blueprint, review score, model answer, sealed, printed or loaded, delivered.
18. **E-exam desk (الامتحانات الإلكترونية):** labs and shifts, readiness checklist, incident log, result-file or OMR import with an exceptions list.
19. **Exam day (يوم الامتحان)**, phone-friendly: attendance, incident, three-step cheating report.
20. **Student view (امتحاناتي):** timetable with hall and seat; result after publication; request tracking.

### 7. Business rules
- **CTL-R1** `[LAW]` Timetable publication and result handoff require a recorded faculty council decision (Law 49/1972 art. 41(21)); departments propose through their councils (art. 55(9)).
- **CTL-R2** `[LAW]` Each course exam committee has at least two members chosen by the faculty council on the department council's request; the Dean chooses only in urgency, which is recorded (Exec. Reg. art. 71). A paper cannot be sealed with fewer than two named members.
- **CTL-R3** `[LAW]` A general examiners' committee (لجنة الممتحنين) per level or department, chaired by the Dean or department head, reviews the result and minutes it before the faculty council (Exec. Reg. art. 71); stage `examiners_committee` requires the minutes.
- **CTL-R4** `[LAW]` Controls are formed under the Dean's supervision, each headed by a professor or assistant professor (Exec. Reg. art. 72); another rank needs an org-admin override with a reason.
- **CTL-R5** `[LAW]` The Dean may assign exam work to teaching staff, other instructors and employees (Exec. Reg. art. 285); remuneration follows arts. 286–298, rates being configuration.
- **CTL-R6** `[LAW]` `deprived` is set only from a faculty council decision taken on department councils' request for unsatisfactory attendance; the student fails those courses (Exec. Reg. art. 69).
- **CTL-R7** `[LAW]` Absence with a compelling excuse accepted by the faculty council is not a failure; absence without one is a failure graded "ضعيف جداً" (Exec. Reg. art. 80). The former two-chance cap was struck down (Supreme Constitutional Court, Case 297/25, 13 February 2005): no cap is enforced, and Control consumes only the excuse outcome.
- **CTL-R8** `[LAW]` Absence from the written part is absence from the course; in year-based profiles a course previously failed or missed without excuse is capped at "مقبول" (Exec. Reg. arts. 83–84).
- **CTL-R9** `[LAW]` A signed red-handed cheating report bars the student from the remaining courses of that exam and marks all its courses failed, pending discipline; otherwise only the disciplinary board or faculty council may annul the exam (Exec. Reg. art. 125).
- **CTL-R10** `[LAW]` Decisions use the 13 penalties of art. 126, the imposing authority checked against art. 127 (professors 1–4; Dean 1–8; university president 1–12; disciplinary board all); investigation, notification and contest rules are those of the Student Affairs chapter (STU-R21–STU-R23), which owns the DisciplinaryCase; Control only reads the recorded decision.
- **CTL-R11** `[LAW]` Passing students are listed alphabetically within each grade; the degree date is the faculty council's approval date (Exec. Reg. art. 73).
- **CTL-R12** `[DEFAULT]` Relatives up to the fourth degree, by blood or marriage, in a cohort bar a person from its control, grading logistics, invigilation and approvals; degree and scope are editable. A membership activates only after a declaration, including "none".
- **CTL-R13** `[DESIGN]` Each cohort in an ExamSession belongs to exactly one control.
- **CTL-R14** `[DESIGN]` A member opens a sheet only with a pushed WorkAssignment for that course, component and duty.
- **CTL-R15** `[DEFAULT]` Entry is never done alone (each sheet has at least two assigned entrants and records both); two review rounds minimum; a reviewer is never the entrant; round two excludes the course's examiners.
- **CTL-R16** `[DESIGN]` One marks store: marks, discrepancies and adjustments live only in Monitoring & Review; Control keeps references, counts and states.
- **CTL-R17** `[DESIGN]` Each student's overall outcome follows the Bylaw (year-based: pass, carry-over, repeat; credit-hour: grades, GPA), reusing the platform's existing computation.
- **CTL-R18** `[DESIGN]` Marks are entered against secret numbers; the vault opens only when all the course's sheets are locked.
- **CTL-R19** `[DESIGN]` A course cannot leave `review` with an open discrepancy or unmatched cover total.
- **CTL-R20** `[DESIGN]` Reopen needs a reason: Control Head before `book_signed`; Vice Dean after it; after `council_approved` only via `post_approval_correction`.
- **CTL-R21** `[DEFAULT]` The mercy rule set is data: cap per course, cap on total, maximum courses, eligibility, excluded grades, priority order. Nothing is seeded; applying needs a council decision reference.
- **CTL-R22** `[DEFAULT]` Grievances are re-tally only (totals, unmarked parts, transfer errors), done by two members other than the original entrants. Window 15 days from publication; the fee has no seed and must be set (zero allowed); refund when an error is proven.
- **CTL-R23** `[DEFAULT]` Booklets return from grading within 7 days; reminder on day 5; Vice Dean alerted on day 8. At least two graders per booklet. Component sheets are accepted before `entry`.
- **CTL-R24** `[DEFAULT]` Retention: booklets and control papers 5 years from council approval; disposal needs committee minutes.
- **CTL-R25** `[DESIGN]` Vault opening and booklet handling need two members checked in on the PresenceRoster.
- **CTL-R26** `[DESIGN]` Control and the Examinations Unit use only the current RosterSnapshot; later changes arrive as RosterAmendments.
- **CTL-R27** `[DESIGN]` Control never publishes. Publication follows a `received` CustodyTransfer; the Data Custodian cannot edit marks and returns errors to Control.
- **CTL-R28** `[DEFAULT]` Results of students with a fee hold are withheld at publication (نتيجة محجوبة), not removed from the book.
- **CTL-R29** `[DEFAULT]` Final timetable at least 15 days before the first exam; preliminary three weeks before.
- **CTL-R30** `[DESIGN]` Hard clashes block publication: a student in two exams in one slot, a hall above exam capacity, an invigilator double-booked or conflicted. Soft counters: more than one exam a day, back-to-back exams.
- **CTL-R31** `[DEFAULT]` Exam capacity, kept by `spaces_labs`, assumes one metre between seats; an exam may split across halls.
- **CTL-R32** `[DEFAULT]` One observer per 25 students, minimum two per hall, 15% reserve, one supervisor per 150 students; check-in 15 minutes early. Entry refused after 30 minutes; no leaving before half time.
- **CTL-R33** `[DEFAULT]` A paper is sealed only when its blueprint maps every question to an outcome and topic weight and the checklist reaches the pass score. Question envelopes are opened on exam morning by a three-member committee, minuted.
- **CTL-R34** `[DESIGN]` Paper content is not stored unless the faculty enables it; by default only the checklist and a fingerprint of the sealed file.
- **CTL-R35** `[DEFAULT]` Machine-scored results enter Monitoring & Review as imported sheets; unreadable sheets go to manual entry; one review round samples 10%; every electronic sitting has a paper fallback.
- **CTL-R36** `[DESIGN]` The Examinations Unit schedules only arrangements approved through `exam_accommodation` or `special_committee` and never sees the diagnosis.
- **CTL-R37** `[DESIGN]` Every custody, vault, reopen, approval and handoff action is audited and visible in Person 360.

### 8. Integrations and notifications
**Monitoring & Review (الرصد والمراجعة) — mandatory instruction.** This service already exists. Before writing Control code: (1) find it in the codebase (search الرصد، المراجعة، monitoring, review, grades, marks); (2) document its entities, roles, statuses, locking, audit and import/export; (3) write a mapping "contract item → existing capability → gap"; (4) close each gap by extending that service; (5) never create a second store of marks; (6) keep every extension additive and inactive for sheets that no Control has claimed, so that with the flag off, or for a course outside every ControlScope, the service behaves exactly as today and its existing tests pass unchanged.

Contract:
1. **Sheet:** one per course offering and component, with maximum mark and scale from the Bylaw.
2. **Blind roster:** rows from the RosterSnapshot, shown by secret number until Control signals `vault_opened`.
3. **Assignments:** Control sends entrants and round-1 and round-2 reviewers per sheet; the service enforces CTL-R14 and CTL-R15.
4. **Windows:** Control opens and closes entry and review per sheet.
5. **Status flags:** Control sends StudentExamStatus; flagged cells take no mark.
6. **Cover total:** a check field compared with the sum of question marks.
7. **Events to Control:** `entry_started`, `entry_completed`, `review_round_completed(n)`, `discrepancy_opened`, `discrepancy_resolved`, `sheet_locked`, `sheet_reopened(reason)`.
8. **Read:** reconciled marks with provenance, for statistics and the result book.
9. **Adjustments:** mercy and grievance corrections are labelled layers (type, decision reference, author) above raw marks.
10. **Reopen:** only through CTL-R20.

Ownership: the service owns entry, review, discrepancies and marks; Control owns scope, grid, custody, anonymity, pipeline, mercy rules, book, approvals, handoff and grievances. The lamps رصد and مراجعة read the service's state.

**IT Unit (`it_unit`) as data custodian.** In: the custodian issues the RosterSnapshot from Student Affairs and registration data, then signed RosterAmendments. Out: after council approval Control hands the ResultSet under a CustodyTransfer; the custodian's screen recounts rows and pass/fail totals, then receives or refuses; on receipt the custodian files it as a read-only record for IT and Student Affairs, exports to the university MIS by file, and publishes. Corrections travel only as a council-approved ResultAmendment through a new transfer.

**Others:** `student_affairs` (excuse outcomes, deprivation decisions; reads filed results; fee Holds are the engine's `financial` Holds placed by Financial Affairs); academic departments (exam committees, graders, component sheets); faculty council (agenda item, decision number); `student_affairs` DisciplinaryCase and the `student_disciplinary_board` (cheating referrals; `legal_affairs` only when the Dean assigns it the investigation); `spaces_labs` (rooms, exam capacities and lab devices in; exam blocks out, FAC-R18); `faculty_affairs` and `financial_affairs` (duty counts for remuneration, grievance fees); `measurement_evaluation` (paper scores); `disability_support` (approved arrangements).
Also: Staff Affairs (approved leave, secondment and retirement dates exclude a person from rota generation and presence days on those dates); `field_training` (training grades arrive as an imported component sheet in Monitoring & Review, never as a second marks list); `measurement_evaluation` (reads reconciled, anonymised marks for `item_analysis` once the course is `council_approved`); postgraduate studies (a postgraduate Control receives `pg_exam_excuse` outcomes and reports to the Vice Dean for Postgraduate Studies and Research, as the catalog says).

**Notifications:** duty assigned; presence day tomorrow; envelope or batch overdue; sheet missing; discrepancy open; book awaiting signature; handoff received or refused; result published; grievance decided; timetable amended.

### 9. Reports, KPIs and printable documents
KPIs: days from exam to handoff per course; overdue batches; discrepancy rate; mercy beneficiaries; pass rate by course and level; grievances upheld; rota fairness spread; handoffs refused.

Documents: قرار تشكيل الكنترولات؛ إقرار الأقارب؛ خطة أعمال الكنترول؛ جدول أيام التواجد؛ بيان توزيع العمل وصلاحيات المراجعة؛ محضر استلام وتسليم كراسات الإجابة؛ محضر فتح مظروف الأسئلة؛ كشف الأرقام السرية؛ كشف الغياب؛ محضر غش؛ بيان تطبيق قواعد الرأفة؛ إحصائية نتيجة المقرر؛ محضر لجنة الممتحنين؛ كشف النتيجة المعتمد؛ محضر تسليم وتسلم النتيجة؛ نتيجة التظلمات؛ محضر إعدام أوراق؛ جدول الامتحانات؛ كشوف اللجان وأرقام الجلوس؛ جدول الملاحظة والمراقبة؛ كشف استحقاق مكافآت الامتحانات؛ استمارة تقويم الورقة الامتحانية؛ جدول المواصفات؛ محضر جلسة امتحان إلكتروني.

### 10. Edge cases and acceptance criteria
- **CTL-AC1** Given Level 3 is ticked for no control, when the admin finishes the wizard, then it is refused and Level 3 is named.
- **CTL-AC2** Given a member declared a nephew in Level 2, when added to the Level 2 control or rota, then it is refused, citing the declaration.
- **CTL-AC3** Given the grid gives member A only "مراجعة أولى" for course X, when A opens course Y or the entry of X, then access is denied.
- **CTL-AC4** Given A is the entrant of a sheet, when the head picks A as its reviewer, then the cell is disabled.
- **CTL-AC5** Given a presence day with one member, when the head saves, then a warning names the day and vault opening is unavailable on it.
- **CTL-AC6** Given an envelope labelled 60, when the receiver confirms 59, then the row turns red, a note is mandatory and the head is notified.
- **CTL-AC7** Given an open discrepancy, when the head advances the course, then it is blocked and the open cells are listed.
- **CTL-AC8** Given no mercy rule set, then apply is disabled; given one, when applied, then raw marks remain retrievable.
- **CTL-AC9** Given no council decision, when the head sends the handoff, then it is refused naming the missing step.
- **CTL-AC10** Given a handoff of 215 rows, when the custodian's recount finds 214, then it becomes `refused` and returns to Control.
- **CTL-AC11** Given a received ResultSet, when the custodian opens a mark, then no edit control exists.
- **CTL-AC12** Given a signed cheating report in course X, then committee heads see "محروم — محضر غش" on the student's later exams and all that exam's courses are flagged.
- **CTL-AC13** Given an excuse accepted after entry, then the status becomes `absent_excused`, statistics exclude the student and the book is re-versioned.
- **CTL-AC14** Given a re-tally changes a total, then an adjustment is recorded, the book version increments and a new handoff is required.
- **CTL-AC15** Given two exams share a student in one slot, when publishing the timetable, then it is blocked and the students are listed.
- **CTL-AC16** Given rota generation, then nobody exceeds average points by more than the tolerance and no conflicted person is placed.
- **CTL-AC17** Given an OMR import with 4 unreadable sheets, then 4 exceptions await manual entry and the sheet cannot lock.
- **CTL-AC18** Given the build is complete, then marks exist only in Monitoring & Review and the mapping document covers every contract item.

### 11. Glossary
| Arabic | Key | Meaning |
|---|---|---|
| الكنترول | control | Committee that monitors the exam and prepares the result |
| لجنة امتحان المقرر | exam_committee | At least two examiners per course |
| لجنة الممتحنين | examiners_committee | General committee reviewing the cohort result |
| أيام التواجد | presence_days | Days each member attends the control |
| الرصد / المراجعة | entry / review | Mark entry and independent re-check |
| قواعد الرأفة | mercy_rules | Council-approved compensation marks |
| التماس إعادة الرصد | result_grievance | Request to re-add marks |
| اللجنة الامتحانية / رقم الجلوس | seating_committee / seat_number | Exam room group and seat identifier |
| جدول المواصفات | blueprint | Topic by cognitive-level weighting table |
| محضر تسليم وتسلم النتيجة | result_custody_transfer | Signed transfer of the approved ResultSet to the IT Unit |

### 12. Assumptions to confirm with the faculty
1. The fourth-degree relatives rule is in every control guide read but in no statute found; confirm degree and scope.
2. Mercy rules: supply the university council decision; nothing is seeded.
3. Grievance window (7–60 days observed) and fee (50–200 EGP observed); whether students may view the booklet.
4. Retention period (5 years in one university archives regulation; two years after graduation in one faculty guide).
5. Exec. Reg. art. 82 assigns final-year exams to sector joint committees; assumed art. 71 applies to all years.
6. Whether a lecturer may head a control when no professor is available.
7. Invigilation ratios, deadlines, lead times, late-entry limits, review sample and remuneration rates; number and types of controls.
8. Whether Controls sit under the Examinations Unit; whether postgraduate Controls report to the postgraduate Vice Dean.
9. The university MIS import layout; where results are published (platform, MIS or both).
10. The electronic exam system in use: the platform manages sittings and imports results; it delivers exams only by reusing an assessment engine already in the platform, if one exists.

---

## B7 — Postgraduate Studies, Scientific Research, Cultural Relations and the Library (الدراسات العليا — البحوث العلمية — العلاقات الثقافية — المكتبة)

### 1. Purpose and real-world context
Four service areas report to the Vice Dean for Postgraduate Studies and Research (وكيل الكلية لشؤون الدراسات العليا والبحوث, hereafter the Vice Dean): Postgraduate Studies (الدراسات العليا), Scientific Research (البحوث العلمية), Cultural Relations (العلاقات الثقافية) and the Library (المكتبة). In the Unit Template Catalog the first three are separate templates (`postgraduate_studies`, `scientific_research`, `cultural_relations`) that the Organization Setup Wizard may merge into one Unit (GOV-R14); the Library is the Unit `library`. Three standing committees of the faculty council advise them (Executive Regulation of Law 49/1972, arts. 27, 29, 31, 32) — the Postgraduate Studies and Research Committee (لجنة الدراسات العليا والبحوث, `postgraduate_research_committee`), the Cultural Relations Committee (لجنة العلاقات العلمية والثقافية الخارجية, `cultural_relations_committee`), the Libraries Committee (لجنة المكتبات, `libraries_committee`) — plus a Research Ethics Committee (لجنة أخلاقيات البحث العلمي, `research_ethics_committee`).

Legal skeleton: Law 49/1972 arts. 172–178 (enrollment, thesis registration, minimum durations, award); Executive Regulation arts. 98–107 (supervision, reports, examiners committee) and 293–295 (supervision and examination rewards); Law 149/2020 (missions, grants, study leave). Durations, extensions, publication and language requirements, similarity limits and fees come from faculty bylaws, so they are configuration. Publication rewards (مكافأة النشر العلمي) have no national tariff: each university council issues its own scheme; the researcher applies in a set window with proofs, the faculty verifies, and a university or faculty account pays.

Pain points: deadlines live in paper files; data is retyped into every council memo; supervisor load and committee validity are checked by hand; reward proofs are re-collected per claim and nobody sees where the money is; library clearance is a physical signature.

### 2. Signature ideas
- **Thesis Journey Roadmap (طريق الرسالة — the UX chapter's Milestone road)** — one road of stations (admission, courses, seminar, registration, reports, publication, similarity, committee, defense, award), each `done / due / blocked`, with a time-remaining gauge; student, supervisor and officer see the same road.
- **Legal Clock (الساعة القانونية)** — every date is computed from the rule profile; a suspension pauses it, an extension lengthens it, and each date shows the rule that produced it.
- **Deadline Radar (رادار المواعيد)** — one list of everything expiring within 90 / 60 / 30 days, with a bulk "prepare extension memos" action.
- **Readiness checklist (قائمة الجاهزية)** — "form examiners committee" unlocks only when every item is green; each red item names what is missing.
- **Supervision seats (مقاعد الإشراف)** — a seat bar per staff member against the rank cap, with warnings while proposing.
- **Reward calculator (حاسبة مكافأة النشر)** — enter a DOI, pick the journal band, and see the amount, each author's share and the missing proofs before applying; afterwards a money trail (رحلة الصرف) shows the claim moving through Financial Affairs.
- **Scholar passport (جواز المبعوث)** — one timeline of travel, reports due, return and service obligation.
- **Live library clearance** — the Library answers clearance referrals automatically.

### 3. Roles and permissions
| Role | Can view | Can do | Delegable by unit head |
|---|---|---|---|
| Vice Dean (organization admin by position) | All four areas | Approve memos and reward claims; decide requests; override blocks with a reason | By Delegation only |
| Unit head (مدير الإدارة / مدير المكتبة) | Own Unit | Assign handlers; edit Regulation & Guide, rule profiles, reward scheme; override a computed date with a reason | Handling, issuing, memo preparation: yes. Profile or scheme editing, overrides: no |
| Postgraduate officer | Student files | Maintain files, prepare memos, record decisions, issue documents | Yes |
| Research officer | Publications, claims, ethics, projects | Verify publications and claims; send payment requests | Yes |
| Cultural relations officer | Mobility cases, agreements, visitors | Open and follow cases; record decisions and reports | Yes |
| Librarian (أمين المكتبة) | Loans, deposits | Lend, return, deposit, clear | Yes |
| Department head / department council secretary | Department's students and research | Propose supervisors and examiners; record seminars and department council decisions | No |
| Supervisor (المشرف) | Own students | File reports, meeting logs, readiness report; propose examiners | No |
| Examiner (عضو لجنة الحكم; outsiders by the engine's SecureLink) | Assigned thesis | Upload individual report; sign collective report | No |
| Ethics committee chair / member | Assigned applications | Review, decide | No |
| Postgraduate student | Own file | Requests, uploads, confirm meeting logs | No |
| Staff member (teaching or assistant) | Own publications, claims, travel, loans, seats | Record publications; submit claims and requests | No |

Reward amounts are visible only to the claimant, co-authors (own share), the unit head, the Vice Dean and Financial Affairs; similarity reports only to the student, supervisors, postgraduate staff and examiners.

### 4. Data entities and state machines
CouncilMemo, CouncilPath and Referral come from the Unified Request Engine and CouncilDecision from the Councils module; all are used unchanged.

- **PGProgram** — degree `diploma|master|phd`, mode `credit_hours|thesis_only`, department (Unit), PGRuleProfile.
- **PGRuleProfile** — versioned numbers: minimum and maximum duration with start events; extension count and length; suspension maximum; report frequency; negative-report limit; registration deadline after courses; supervisor count range, caps per rank, kinship degree; publication requirement; similarity limits and checking body; language scores and validity; digital-skills certificate; committee validity; defense waiting days; waiting months after a supervisor change. A student keeps the version in force at enrollment unless migrated.
- **PGEnrollment** — Person, PGProgram, date, profile version. States: `applicant` (متقدم) → `admitted` (مقبول) or `not_admitted` (غير مقبول) → `enrolled` (مقيد) → `proposal_stage` (إعداد الخطة) → `thesis_registered` (مسجل) → `ready_for_defense` (صالح للمناقشة) → `committee_formed` (شُكلت اللجنة) → `defended` (تمت المناقشة) → [`corrections` (تصويبات)] → `award_in_councils` (إجراءات المنح) → `awarded` (مُنح الدرجة). Diplomas go from `enrolled` to `award_in_councils`. An expired committee returns `committee_formed` to `ready_for_defense`. From `defended`, outcome `resubmit` returns to `thesis_registered` and `rejected` opens a cancellation memo. Side states: `suspended` (موقوف القيد) ⇄ the previous state; `cancelled` (ملغى القيد) from any state before `awarded`, left only through `pg_re_enrollment` to `enrolled`; `withdrawn` (منسحب) before enrollment. Flag `extended`.
- **Milestone** — type, due date, source rule, status `upcoming|due|done|overdue|waived`, override reason. **ClockEvent** — `suspension|extension`, from/to, CouncilDecision.
- **Thesis** — Arabic and English titles, research-plan theme, registration date, title history. **SupervisorAssignment** — Person or outsider, role `main|co|external`, from/to, change reason.
- **Seminar**; **ProgressReport** (period, rating `satisfactory|unsatisfactory`, signatures); **SupervisionMeeting** (date, notes, agreed actions, student confirmation).
- **SimilarityCheck** — stage `proposal|thesis`, checking body, overall %, largest-source %, report file, certificate number, result `pass|fail`.
- **ExaminersCommittee** — members (external flag, vote group), chair, approval date, expiry, defense date and place; `proposed → approved | rejected`; `approved → concluded | expired`. **ExaminerReport** `individual|collective`. **DefenseOutcome** `accepted|accepted_with_corrections|resubmit|rejected`.
- **Publication** — DOI (unique), title, type, venue, year, index, quartile or percentile and its year, authors (order, Person or outsider, affiliation shown, corresponding flag); links to Thesis, ResearchProject, RewardClaim.
- **RewardScheme** — issuing university decision, validity, eligible applicant categories, eligible indexes, excluded publication types, affiliation condition, `tier_basis` (`quartile|percentile|flat`), band table (discipline group × index × band → amount), special rows (named journals, patent, book), `share_rule` (`by_agreement|equal_internal|by_position`), external-co-author factor, maximum author count, cap per researcher per year, submission windows, recency months, proof list, ban months, payer (`faculty|university`), BudgetLine. Versioned; `draft → active → retired`.
- **RewardClaim** — Publication, scheme version, window, band, amount, shares, proofs. `draft` (مسودة) → `submitted` (مقدم) ⇄ `returned` (مطلوب استيفاء) → `verified` (تمت المراجعة) → `approved` (معتمد) → `payment_requested` (طلب صرف) ⇄ `on_hold_no_funds` (معلق لعدم توافر اعتماد) → `paid` (تم الصرف); `rejected` (مرفوض) from `submitted` or `verified`; `forfeited` (مسحوب) from `approved` onward.
- **EthicsApplication** — `submitted → under_review ⇄ revisions_requested → approved | rejected`; certificate number.
- **ResearchPlan** (themes per department, period); **ResearchProject** (funder, budget, period, team, reports; `proposed → approved → running → closed`, or `rejected`); **Patent**.
- **MobilityCase** — Person, type `scientific_mission|study_leave|mission|joint_supervision|conference|visitor`, host, dates, funding, guarantor, decisions, return date, service-obligation end; `proposed → approved → travelling → returned → closed`, or `rejected | cancelled`. **ScholarReport** `due → submitted → accepted`, or `due → overdue → submitted`.
- **Agreement** — the single Agreement entity and PartnerOrganization registry of the student-life and community chapter are reused (agreements made here carry `kind` = `academic` and take Path CR at the `council` stage); this chapter adds only follow-up reports and the exit `active → terminated`.
- **Loan** `on_loan → returned`; `on_loan → overdue → returned`; `overdue → lost → settled`. **LibraryItem** (optional ledger); **ThesisDeposit** (paper and PDF flags, receipt number); the Library's ClearanceLine evaluator (the engine's ClearanceLine, `cleared | has_dues` with the open items; no private clearance entity).

### 5. Services and request types
All run on the Unified Request Engine; a postgraduate student is an ordinary applicant who may also use other Units' services. Any step may add a Referral to a department council or the faculty council. **Path PG** (a CouncilPath) = department council → Postgraduate Studies and Research Committee → faculty council → university decision recorded (deciding body in brackets). **Path CR** = the same with the Cultural Relations Committee instead. SLA = faculty-internal working days.

| Arabic name | Key | Who can apply | Required documents | Workflow and approvers | Referral targets | SLA |
|---|---|---|---|---|---|---|
| طلب التقدم والقيد | `pg_admission` | external/alumni, assistant staff, employees | certificates and transcript, national ID, birth certificate, photos, military status, employer approval | officer check → Path PG [Vice President] → fee charge | Financial Affairs | 20 |
| إفادة قيد / بيان درجات / خطاب تسهيل مهمة | `pg_certificate`, `pg_letter` | postgraduate student, alumni | — | officer → unit head | Financial Affairs (fee) | 5 |
| تسجيل موضوع الرسالة | `thesis_registration` | postgraduate student | proposal, seminar record, topic non-duplication statement, similarity result, ethics approval | supervisor → Path PG [university Postgraduate Studies and Research Council] | checking body, ethics committee | 20 |
| تشكيل / تعديل لجنة الإشراف | `supervision_change` | supervisor, student, department head | reason; withdrawal letter | Path PG | — | 20 |
| تعديل عنوان الرسالة | `title_change` | supervisor | justification; if substantial (جوهري), new similarity and ethics | department council; Path PG if substantial | — | 10 |
| مد القيد | `enrollment_extension` | student | supervisor's report and consent | supervisor → Path PG | — | 20 |
| إيقاف القيد | `pg_enrollment_suspension` | student | proof of reason | Path PG | — | 20 |
| إلغاء القيد / إعادة القيد | `pg_enrollment_cancel`, `pg_re_enrollment` | student, supervisor, officer | reason | Path PG | Financial Affairs (dues) | 20 |
| عذر عن امتحان | `pg_exam_excuse` | student | proof | Postgraduate Studies and Research Committee → faculty council | Control | 10 |
| فحص الاقتباس | `similarity_check` | student, staff | file | officer → Referral to checking body → result recorded | checking body | 15 |
| تشكيل / تجديد لجنة الحكم والمناقشة | `defense_committee` | main supervisor | readiness report; green checklist | Path PG [Vice President] | — | 20 |
| منح الدرجة | `degree_award` | officer (opened automatically) | examiner reports, corrections statement, abstracts, deposit receipt | Postgraduate Studies and Research Committee → faculty council → university council | Library | 20 |
| بيان إشراف | `supervision_statement` | staff | — | officer | — | 3 |
| موافقة أخلاقيات البحث | `ethics_approval` | students, staff | protocol, tools, consent form | secretary → two reviewers → chair | — | 15 |
| مكافأة النشر العلمي | `publication_reward` | staff, assistant staff, postgraduate students | scheme proof list | research officer verifies → Vice Dean approves → payment request | Financial Affairs; university; councils if the scheme requires | 15 |
| تسجيل مشروع بحثي / براءة اختراع | `research_project`, `patent_record` | staff | proposal, budget, funder letter | department council → faculty council → university | Financial Affairs | 20 |
| حضور مؤتمر | `conference_travel` | staff, assistant staff | paper acceptance, invitation, cost estimate | Path CR | Financial Affairs, Staff Affairs | 20 |
| مد مهمة أو إجازة دراسية | `mobility_extension` | scholar | host or supervisor report | Path CR | Staff Affairs | 20 |
| تقرير مبعوث / تقرير عودة | `scholar_report`, `return_report` | scholar | report, research copies | officer → department council | Staff Affairs | 7 |
| اتفاقية تعاون / أستاذ زائر | `agreement`, `visiting_professor` | department head | draft, CV, programme | Path CR | — | 20 |
| إيداع رسالة | `thesis_deposit` | postgraduate student | paper copy, PDF | librarian | — | 2 |
| إخلاء طرف المكتبة | `library_clearance` | anyone, as a standalone statement; inside another Unit's clearance request the Library answers its ClearanceLine instead | — | automatic; librarian if dues | — | same day |
| اقتراح شراء كتاب / حساب بنك المعرفة | `acquisition_suggestion`, `ekb_account` | staff, students | title | librarian → Libraries Committee (purchases) | Procurement | 5 |

The request types `scientific_mission`, `study_leave`, `sabbatical` and `secondment` belong to the Staff Affairs chapter; their CouncilPath must include the Cultural Relations Committee and, on approval, create a MobilityCase here.

### 6. Screens
1. **Sector home** — four large tiles (الدراسات العليا، البحوث العلمية، العلاقات الثقافية، المكتبة), the Deadline Radar and "memos awaiting council". Empty state: "لا توجد مواعيد خلال 90 يومًا".
2. **Postgraduate students table** — filters (degree, department, stage, supervisor, risk); multi-select bulk actions: prepare extension memos, send reminders, export.
3. **Student file** — Roadmap on top; vertical tabs: البيانات، المقررات، الرسالة والإشراف، التقارير واللقاءات، الطلبات، الرسوم، المستندات، السجل. Clicking a blocked station lists the missing items and the rule.
4. **Rule profile editor** — plain Arabic sentences with editable numbers ("يجب الانتهاء من الماجستير خلال «10» فصول من القيد"), each with its reference text; saving shows an impact preview.
5. **Examiners committee wizard** — step 1 readiness checklist; step 2 members with external flags and kinship declaration; step 3 dates and memo preview. Errors name the rule.
6. **Supervision seats** — one bar per staff member; click to list students and stages.
7. **Research home** — tiles: الخطة البحثية، الأبحاث المنشورة، مكافآت النشر، أخلاقيات البحث، المشروعات، براءات الاختراع. The publication form is DOI-first; if lookup fails, manual entry with a note.
8. **Reward claim wizard** — (1) choose or add the publication; (2) the scheme's band table with the matching row highlighted; (3) authors and shares; (4) proofs and declaration. The amount and each share are shown before submission; the claim page shows the money trail. Errors: "خارج فترة التقديم", "سبق صرف مكافأة لهذا البحث".
9. **Reward scheme editor** — band table, share-rule sentence, windows, proof checklist, and a "try a paper" box that previews the result.
10. **Cultural relations board** — MobilityCase cards by state; scholars abroad with next report due; agreements with expiry.
11. **Library desk** — find borrower → loans and limit → lend or return; thesis shelf (رف الرسائل), a searchable bookshelf of deposited theses; clearance lookup. In `external_catalogue` mode only deposits and clearance appear.

Council memos use the Request Engine memo editor with this chapter's templates. Every list has a named empty state.

### 7. Business rules
- **PGR-R1** `[LAW]` Law 49/1972 art. 174: `enrolled` requires the department council's opinion, the faculty council's approval and the Vice President's endorsement, each recorded.
- **PGR-R2** `[LAW]` Art. 175: `thesis_registered`, and cancelling a registration, require a decision reference of the university Postgraduate Studies and Research Council, requested by the faculty council after the department council's opinion.
- **PGR-R3** `[LAW]` Art. 172: `awarded` requires a university council decision reference.
- **PGR-R4** `[LAW]` Arts. 176–178: no award memo before one year (diploma), two years (master's) or two years of research (PhD), counted from the profile's start event.
- **PGR-R5** `[LAW]` Executive Regulation art. 98: the main supervisor is a professor or assistant professor appointed by the faculty council on the department council's proposal; a lecturer (مدرس) may only co-supervise.
- **PGR-R6** `[LAW]` Art. 100: when a supervisor is seconded outside the university, open a `supervision_change` task requiring a progress report and a replacement or added supervisor.
- **PGR-R7** `[LAW]` Art. 102: a progress report is due at least at the end of each academic year and goes to the department council, then the faculty council.
- **PGR-R8** `[LAW]` Art. 103: `defense_committee` requires the supervisors' readiness report (تقرير الصلاحية) with a proposed committee.
- **PGR-R9** `[LAW]` Art. 104: three members, one being the supervisor; several supervisors may sit but share one vote; the chair is the most senior professor; at least one member from outside the faculty (master's) or outside the university (PhD); `approved` only with the Vice President's approval.
- **PGR-R10** `[LAW]` Art. 105: `degree_award` requires every member's individual report and the collective report.
- **PGR-R11** `[LAW]` Art. 107: outcome `resubmit` requires a faculty council decision on the committee's proposal, and then a new committee.
- **PGR-R12** `[LAW]` Arts. 293–295: supervision rewards are payable only after the defense, shared equally between supervisors, under an annual cap; each examiner earns a per-thesis reward. Amounts are editable rule cards in Financial Affairs.
- **PGR-R13** `[LAW]` Law 49/1972 art. 87: a scientific mission lasts one year, renewable once, and closes only with a report and research copies.
- **PGR-R14** `[LAW]` Law 149/2020 arts. 16, 19, 24: a mission or study-leave case needs a guarantor (except unpaid study leave) and a study report every six months, and carries a service obligation equal to the time abroad, capped at five years.
- **PGR-R15** `[DEFAULT]` Maximum 10 semesters from enrollment; extensions up to 2 (master's) or 4 (PhD) semesters; suspension up to one year, excluded from the maximum; thesis registration within 12 months of finishing courses.
- **PGR-R16** `[DEFAULT]` Progress report every six months; two consecutive `unsatisfactory` reports draft a cancellation memo.
- **PGR-R17** `[DEFAULT]` Supervision caps: professor 20, assistant professor 15, lecturer 10; no kinship to the fourth degree between student and supervisor or examiner; six months between a supervisor change and a committee.
- **PGR-R18** `[DEFAULT]` Before the committee: one Scopus/Web of Science paper (master's), two (PhD); language certificate (TOEFL 400 / 500 or equivalent) valid two years. Before award: digital-skills certificate.
- **PGR-R19** `[DEFAULT]` Similarity is measured by the configured checking body (seed: the university Digital Library Unit, وحدة المكتبة الرقمية), which also issues the topic non-duplication statement; the system only records results. Seed: overall limit 25%, single-source limit unset. A `fail` blocks the next station.
- **PGR-R20** `[DEFAULT]` Committee validity six months; defense at least 15 days after approval.
- **PGR-R21** `[DEFAULT]` A claim is accepted only inside an open window, for a publication showing the university affiliation, of an eligible type and index, published within the recency months. Amount = band amount × factors; shares total 100%; the yearly cap applies per researcher.
- **PGR-R22** `[DEFAULT]` One reward per Publication, ever. Proven false data sets `forfeited` and bans all authors for the ban months (seed 12).
- **PGR-R23** `[DEFAULT]` Conference support needs an accepted paper; at most half of a department attends one conference; settlement documents are due 15 days after return.
- **PGR-R24** `[DEFAULT]` Loans: staff 3, assistant staff 2, employees 2, students 1, for one renewable week; references, periodicals, theses and single copies are not lent; a lost item is replaced or paid at double price plus 20%.
- **PGR-R25** `[DESIGN]` An `approved` claim creates one Financial Affairs payment request; `paid` requires its payment reference; a failed budget availability check sets `on_hold_no_funds`.
- **PGR-R26** `[DESIGN]` Every computed date stores its rule and events; a manual override needs a reason, is flagged and stops recalculation of that date.
- **PGR-R27** `[DESIGN]` Alerts 90, 60 and 30 days before any expiry go to the student, supervisor and officer.
- **PGR-R28** `[DESIGN]` A council-path request cannot close without a CouncilDecision at each level.
- **PGR-R29** `[DESIGN]` Clearance is `cleared` only with no open Loan and, for degree candidates, a ThesisDeposit.
- **PGR-R30** `[DESIGN]` Editing a profile or scheme never changes existing students or claims silently; claims keep their scheme version.
- **PGR-R31** `[DESIGN]` Library mode is `platform_ledger` or `external_catalogue`; in the latter the librarian confirms clearance after checking the external catalogue.

### 8. Integrations and notifications
- **Councils** — memos enter the council inbox; decisions return to every linked request.
- **Financial Affairs** — (a) fees come from its FeeSchedule; the checklist reads StudentCharge status. (b) Publication reward: the payment request is an `entitlement_claim` carrying payees, shares, the scheme's decision reference and BudgetLine; Financial Affairs runs the budget availability check and answers `available` (the amount is reserved) or `unavailable`, then reports `paid` with reference and date. When the payer is the university, it records the forwarding letter and the university's payment reference instead. (c) After each defense the system sends supervisors, examiners, degree and defense date for the arts. 293–295 entitlement sheet. (d) Conference advances and settlement. (e) Project budgets.
- **Staff Affairs** — receives MobilityCase dates and return reports; sends supervisors' secondments and long leaves; career-long caps stay there; an awarded degree is notified to Staff Affairs, which opens `appointment_on_degree` and resolves the degree clock.
- **Departments, Registration and Control (الرصد والمراجعة)** — research plan, seminars, postgraduate course registration and results.
- **Clearance (إخلاء الطرف)** — the Library sets its ClearanceLine in Student Affairs' `student_clearance` and Staff Affairs' `clearance`, and is checked by `degree_award`.
- **Person 360 Profile** — postgraduate file, theses supervised, publications, rewards, travel, loans.
- **External, no live link in version 1** — similarity and impact-factor results are uploaded files; the Future Library System (نظام المستقبل لإدارة المكتبات) stays the catalogue of record where the faculty uses it; Egyptian Knowledge Bank (بنك المعرفة المصري) accounts are only logged as issued; ORCID and Scopus are stored links.

Notifications: deadline alerts; request stage changes; report due; committee approved or expiring; defense date; claim returned, approved, on hold, paid; scholar report due; overdue loan.

### 9. Reports, KPIs and printable documents
KPIs: students per stage; average time to degree; students at risk; overdue reports; seats used per supervisor; publications per year by index and band; claims by state and amount paid; scholars abroad and overdue reports; agreements expiring; loans overdue; theses deposited.

Documents: إفادة قيد؛ بيان درجات؛ إفادة تسجيل رسالة؛ نموذج تسجيل موضوع الرسالة؛ التقرير الدوري للمشرف؛ تقرير صلاحية الرسالة؛ قرار تشكيل لجنة الحكم والمناقشة؛ التقرير الفردي؛ التقرير الجماعي؛ محضر المناقشة؛ إفادة تصويب الرسالة؛ بيان إشراف؛ شهادة موافقة لجنة أخلاقيات البحث العلمي؛ استمارة مكافأة النشر العلمي؛ كشف مستحقي مكافآت النشر؛ مذكرة سفر لحضور مؤتمر؛ تقرير العودة من مهمة علمية؛ إيصال إيداع رسالة؛ إخلاء طرف المكتبة.

### 10. Edge cases and acceptance criteria
- **PGR-AC1** Given a master's student in semester 9 of 10, when the radar runs, then the student is listed "at risk" and one action drafts the extension memo.
- **PGR-AC2** Given an approved six-month suspension, when its decision is recorded, then every later milestone moves six months and the log names the decision.
- **PGR-AC3** Given a proposed PhD committee with no member from outside the university, when saved, then it is blocked citing PGR-R9.
- **PGR-AC4** Given a lecturer proposed as sole supervisor, when saved, then it is blocked citing PGR-R5.
- **PGR-AC5** Given a committee approved more than six months ago with no defense, when a defense date is entered, then it is refused, the enrollment returns to `ready_for_defense` and a renewal request is offered.
- **PGR-AC6** Given a supervisor at the cap, when proposed again, then a warning appears and only the unit head may override with a reason.
- **PGR-AC7** Given two consecutive unsatisfactory reports, when the second is signed, then a cancellation memo draft exists and the Vice Dean is notified.
- **PGR-AC8** Given outcome `resubmit`, when the faculty council decision is recorded, then the enrollment is `thesis_registered` and the old committee is `concluded`.
- **PGR-AC9** Given a similarity result above the configured limit, when recorded, then it is `fail` and the checklist shows it red.
- **PGR-AC10** Given a Q1 paper by two internal authors and one outside author, in a scheme with a 50% external-co-author factor and `equal_internal`, when calculated, then each internal share is a quarter of the Q1 amount.
- **PGR-AC11** Given a Publication already rewarded, when any author claims it again, then submission is refused naming the earlier claim.
- **PGR-AC12** Given an `approved` claim whose BudgetLine lacks funds, when the payment request is created, then the claim is `on_hold_no_funds` with the reason shown; after funds are added and rechecked it returns to `payment_requested`.
- **PGR-AC13** Given no open window, when a claim is submitted, then it is refused and the next opening date is shown.
- **PGR-AC14** Given a scholar report 30 days overdue, then the officer and department head are alerted and `mobility_extension` is blocked.
- **PGR-AC15** Given open loans, when clearance is requested, then the result is `has_dues` listing the items.
- **PGR-AC16** Given a profile edit, when saved, then existing students keep their dates until migrated.
- **PGR-AC17** Given a defense recorded for a thesis with two supervisors, then Financial Affairs receives two equal supervision lines and one line per examiner.

### 11. Glossary
| Arabic | Key | Meaning |
|---|---|---|
| القيد | `enrollment` | Admission onto a postgraduate degree |
| تسجيل موضوع الرسالة | `thesis_registration` | Formal approval of the thesis topic |
| لجنة الإشراف / السيمنار | `supervision_committee` / `seminar` | The appointed supervisors / public presentation of the proposal or results |
| مد / إيقاف / إلغاء القيد | `extension` / `suspension` / `cancellation` | Extra time / paused clock / termination |
| تقرير الصلاحية | `readiness_report` | Supervisors' statement that the thesis is ready |
| لجنة الحكم والمناقشة | `defense_committee` | Three-member defense committee |
| التقرير الفردي / الجماعي | `individual_report` / `collective_report` | Examiner and committee reports |
| منح الدرجة | `degree_award` | Award by the university council |
| فحص الاقتباس | `similarity_check` | Similarity measurement by the checking body |
| إفادة عدم تكرار الموضوع | `topic_non_duplication` | Statement that the topic is not registered elsewhere |
| مكافأة النشر العلمي | `publication_reward` | Payment for an indexed publication |
| فترة التقديم | `submission_window` | Period in which claims are accepted |
| المبعوث | `scholar` | Person sent on a mission or study leave |
| إيداع الرسالة | `thesis_deposit` | Handing thesis copies to the library |
| إخلاء طرف | `clearance` | Proof of no outstanding obligations |

### 12. Assumptions to confirm with the faculty
1. **Publication reward scheme.** Two inactive example schemes are seeded: percentile-based (Ain Shams 2021: EGP 4,000 to 70,000 across eight impact-factor percentile bands; 100,000 for Science or Nature; 3,000 without impact factor; windows January and July; shares by authors' agreement) and quartile-based (Mansoura 2022: Web of Science Q1 15,000, Q2 12,000, Q3 7,000, Q4 5,000; 50% when authors from outside the university take part). The faculty must enter its own university's decision, payer and BudgetLine before activating a scheme.
2. **Similarity limits.** Alexandria: 25% overall, 15% per source. Aswan: 40% overall, 25% per source. Confirm both limits and the checking body.
3. **Fees.** No amounts are seeded.
4. **Supervision and examination amounts.** Reproductions of arts. 293–295 differ (older text 50 / 100 with a 300 cap; a university copy 400 / 1,000 with a 4,000 cap, examiners 100 / 250). Confirm current amounts in Financial Affairs.
5. **Numbers in PGR-R15 to PGR-R20 and PGR-R23** are seeded from Benha and Aswan bylaws; confirm against the faculty's own.
6. **Library mode.** Confirm whether circulation runs in the Future Library System (then use `external_catalogue`) and the faculty's loan limits.
7. **Security review for travel and visitors** is handled at university level; only its outcome is recorded.
8. **Unit split.** Confirm whether Postgraduate Studies, Research and Cultural Relations are one department or three.
9. **Faculty journal and conferences** use only the standard Unit skeleton in version 1.
10. **Postgraduate course registration and grading** are assumed to be provided by the Registration and Control chapters.

---

## B8 — Spaces & Laboratories, Maintenance, and Planning & Timetabling (المعامل والمدرجات والقاعات — الصيانة — التخطيط والجداول)

### 1. Purpose and real-world context
Three Unit templates share one **Space register** (سجل الأماكن): Spaces & Labs (`spaces_labs`, خدمات المعامل والمدرجات والقاعات), Maintenance (`maintenance`, الصيانة) and Planning & Timetabling (`planning_timetabling`, وحدة التخطيط والجداول الدراسية). Today lab keepers (أمين المعمل) hold paper device cards and custody books, check each lab before term and post the approved timetable on its door. Faults are reported verbally; maintenance plans define no reporting procedure, response times or KPIs. The timetable is assembled in Excel.

Legal basis. Law 49/1972 art. 41 gives the Faculty Council (مجلس الكلية) the plan for buildings, labs and equipment (item 2) and the distribution of lectures and practical sessions (item 20); art. 55(7) gives the Department Council its proposal. Executive Regulation (Presidential Decree 809/1975): art. 27 (technical committees), art. 30 (Labs & Scientific Devices Committee), art. 42 (department head drafts the distribution), art. 279 (weekly teaching quota by rank). Law 182/2018 governs outside repair and purchases; Labour Law 14/2025, Book Four, workplace safety. NAQAAE standards require suitable halls and labs, periodic maintenance, safety, and executive plans with follow-up.

Pain points: scattered room data; clashes found in week 1; lab groups larger than working PCs; lost fault reports; no downtime or cost history. Integration only, never duplicated here: custody ledger and scrapping (Warehouses), purchasing (Procurement), exam timetable (Examinations).

### 2. Signature ideas
- **My Spaces (أماكني).** The responsible employee opens one page per room showing everything — capacity, contents, timetable, faults, safety — and edits it in place.
- **Room Card wall (بطاقات الأماكن).** Each Space is a card drawn with the UX chapter's Room door metaphor (باب القاعة), with a live colour band and a text label: free, busy, out of service.
- **Door QR, report in 10 seconds.** Scan, tap a fault icon, send. Already reported? One tap "me too" (وأنا أيضاً).
- **A fault takes the room out of the timetable.** A confirmed blocking fault lists affected lectures with relocation suggestions.
- **Capacity-fit dot (مؤشر الملاءمة)** on every placement; for labs it compares group size with *working* stations.
- **Assisted timetabling.** Placement by the menu action «نقل إلى…» (drag-and-drop is an optional shortcut, UX-R52) with live clash warnings, "Suggest" (اقتراح) and "Auto-place the rest" (توزيع الباقي), which never moves locked items.
- **Ramadan switch.** Periods are numbers; a dated time profile remaps clock times without rebuilding the timetable.
- **Plan as a road (طريق الخطة).** Goals are lanes; initiatives are milestones coloured by status.

### 3. Roles and permissions
| Role | Can view | Can do | Delegable by Unit Head |
|---|---|---|---|
| Dean, Vice Deans (organization admins) | Everything | Approve and publish timetable, approve plans, override any step | Via core Delegation |
| Spaces Head (مدير المعامل), Head of `spaces_labs` | All Spaces, bookings, usage | Create and retire Spaces, assign keepers, set booking policy, approve bookings | Booking approval and editing per Space |
| Space Keeper (مسؤول المكان; label per Space: أمين المعمل / مسؤول القاعة) and Backup Keeper (البديل) | Own Spaces in full | Edit own Spaces (FAC-R6), sign readiness check, approve bookings, confirm usage and blocking faults | — |
| Maintenance Head (رئيس قسم الصيانة), Head of `maintenance` | All tickets, plans, contracts | Prioritise, assign, close; manage preventive plans and contracts; propose scrapping | Assignment and closing per sector |
| Technician (فني الصيانة) | Assigned tickets and tasks | Update status, log work, request parts | — |
| Planning Head (مدير الوحدة), Head of `planning_timetabling` | All timetable and plan data | Assign the next roles; send versions and plans for approval | Timetable editing; KPI entry |
| Timetable Coordinator (منسق الجداول); Planning Officer (مسؤول التخطيط) | Timetable data; plans and KPIs | Build drafts, change rooms after publication; maintain plans, readings, progress reports | — |
| Department Head (رئيس مجلس القسم) | Department activities, loads, grid | Complete activity needs (periods, Space type, features), sign off, request changes; instructors come from TeachingAssignment | Data entry to a department timetable delegate |
| Timetable Committee (لجنة الجداول الدراسية, `timetable_committee`, a `committee` Unit chaired by the Vice Dean for Education and Student Affairs) | Draft versions, conflicts, loads | Return a version or recommend approval | — |
| Labs & Scientific Devices Committee (لجنة المختبرات والأجهزة العلمية, `labs_devices_committee`) | Yearly lab pack, device calendar | Record decisions on needs, sharing rules, budget | — |
| Any signed-in person; Guest (QR scan) | Room cards, published timetable, own items; guest: public room card | Request booking, report fault; guest: report fault | — |

### 4. Data entities and state machines
Every request in section 5 runs on the Unified Request Engine; Booking and Ticket are domain records, each linked one-to-one to its Request (`space_booking`, `fault_report`). The Request itself uses only the engine's statuses; the statuses below belong to the record and appear on the Request as SubStatus labels (e.g., `waiting` pauses the SLA under `under_review`), never as new request statuses or transitions.
- **Building** — name, code, ramp/lift, link to the crisis-management chapter's EmergencyPlan and Drill records (read here, kept there; FAC-R9 and FAC-R24 check them).
- **Space** — code, Arabic name, type (`lecture_hall` مدرج | `classroom` قاعة | `computer_lab` معمل حاسب | `specialised_lab` معمل متخصص | `meeting_room` | `office` | `store`), building, floor, area_m2, `capacity_teaching`, `capacity_exam`, station count, computed `working_stations`, features, accessibility, photos, installed software (name, version, licence expiry), owning Unit, primary and backup keeper, booking policy (`open` | `approval` | `restricted`), check-in required, extinguisher count and expiry, exits, hazard notes. Status: `draft` (مسودة) → `active` (متاحة) ⇄ `out_of_service` (خارج الخدمة); `active` ⇄ `under_renovation` (تحت التجديد); any → `retired` (ملغاة, final).
- **SpaceItem** — read-only pointer to a Warehouses custody item (tag, name, serial, custodian) plus fields owned here: position and condition (`working` يعمل | `faulty` معطل | `under_repair` تحت الإصلاح | `scrap_proposed` مقترح تكهينه); warranty end and vendor are read from the Warehouses Asset and its SupplyOrder.
- **Booking** — Space, requester, purpose, single or recurring slots, attendees. `pending` (قيد المراجعة) → `approved` (مقبول) → `in_use` (قيد الاستخدام) → `completed` (منتهٍ); `pending` → `rejected` (مرفوض); `pending`/`approved` → `cancelled` (ملغى); `approved` → `no_show` (لم يُستخدم).
- **UsageEntry** (سجل استخدام المعمل) — Space, slot, group, supervisor, attendance count; pre-filled from timetable or booking, confirmed by the keeper.
- **ReadinessCheck** (قائمة فحص الجاهزية) — Space, term, lines (OK / not OK / not applicable), signer; `due` (مستحقة) → `signed` (موقّعة).
- **Ticket** (بلاغ عطل) — target (Space and/or SpaceItem), sector (configurable; seed: AC, computers, electrical, plumbing, audio-visual, carpentry, safety, cleanliness), photos, reporter, blocks-use flag, priority, assignee, me-too list, work log, parts, outside-repair record (vendor, order reference, cost), computed downtime. `new` (جديد) → `assigned` (مُسند) → `in_progress` (قيد الإصلاح) ⇄ `waiting` (في الانتظار: parts | outside repair) → `fixed` (تم الإصلاح) → `closed` (مغلق); `new` → `duplicate` (مكرر) | `rejected` (مرفوض); `in_progress`/`waiting` → `cannot_repair` (تعذر الإصلاح) → `closed`; `fixed`/`closed` → `reopened` (أُعيد فتحه) → `assigned`.
- **PreventivePlan** — target (item, sector or Space), checklist, frequency, responsible; generates **PreventiveTask**: `due` (مستحقة) → `done` (تمت) | `skipped` (لم تُنفذ, with reason); `due` → `overdue` (متأخرة) → `done` | `skipped`.
- **VendorContract** — vendor, scope, dates, Procurement reference; expiry badge.
- **TermCalendar** — the teaching weeks of a Term (the registration chapter's Term owns term dates and windows; none are re-entered here); **TimeGrid** (working days, numbered periods); **TimeProfile** (clock time per period for a date range).
- **StudentGroup** — program, level, section (شعبة), lab group (مجموعة عملي), parent group, expected and enrolled size.
- **TeachingActivity** — the timetabling view of one Section of the registration chapter's CourseOffering (no second offering or section list), kind (lecture | section | lab), groups (several = shared course), instructors read from that chapter's TeachingAssignment, periods per meeting, meetings per week, required Space type, features and software.
- **AvailabilityRule** — instructor, group or Space; unavailable, preferred or free day; periods.
- **TimetableVersion** — term, number, revision. `draft` (مسودة) → `department_review` (مراجعة الأقسام) → `committee_review` (مراجعة اللجنة) → `approved` (معتمد) → `published` (منشور) → `superseded` (مُستبدل); either review → `draft` when returned. Holds **Placement** (activity, day, period, Space, locked, fit) and computed **Conflict** (hard | soft, rule, objects).
- **TeachingLoad** — per instructor: weekly hours, quota, excess, shortfall.
- **Plan** — kind (`strategic` | `executive` | `staff_needs` | `capacity_study`), period, approval reference. `draft` (مسودة) → `under_review` (قيد المراجعة) → `approved` (معتمدة) → `active` (سارية) → `closed` (مغلقة); `under_review` → `draft`. Tree: **Goal** (غاية) → **Objective** (هدف) → **Initiative** (نشاط: responsible Unit, dates, cost, evidence, quality-standard tags; `not_started` (لم يبدأ) → `on_track` (منتظم) ⇄ `at_risk` (متعثر) → `done` (منجز) | `cancelled` (ملغى); `late` (متأخر) is computed) and **KPI** (unit, baseline, yearly targets, readings). **PlanProgressReport** per period (the postgraduate chapter's ProgressReport is a different entity).
- **CapacityStudy** (دراسة الطاقة الاستيعابية) — per program: seats, lab places, PCs, staff, computed ceiling, limiting factor. **StaffNeed** — department, year, rank, count, justification.

### 5. Services and request types
| Arabic name | Key | Who can apply | Required documents | Workflow and approvers | Referral targets | Default SLA |
|---|---|---|---|---|---|---|
| حجز قاعة أو معمل | `space_booking` | Staff, assistants, employees, Units | Purpose, slots, attendees | Automatic if policy `open` and no clash; else Space Keeper → Spaces Head | Vice Dean, Examinations | 1 working day |
| اعتذار ومحاضرة تعويضية | `makeup_lecture` | Teaching and assistant staff | Course, cancelled date, proposed slot | Clash check → Department Head | Timetable Coordinator | 1 day |
| حجز جهاز علمي مشترك | `device_session` | Staff, postgraduates | Device, supervisor, duration | Space Keeper → owning Department Head | `labs_devices_committee` | 3 days |
| طلب تثبيت برنامج بالمعمل | `software_install` | Teaching staff | Software, licence, labs, needed-by date | Space Keeper → Maintenance | IT Unit | 5 days |
| بلاغ عطل | `fault_report` | Anyone; guests via QR | Fault icon; photo optional | Maintenance Head assigns → Technician fixes → reporter confirms | Warehouses, Procurement | By priority (FAC-R17) |
| طلب إصلاح خارجي | `external_repair` | Maintenance Head | Technical report | Maintenance Head → Faculty Secretary (أمين الكلية) | Procurement | 15 days |
| طلب صرف قطع غيار | `spare_parts_issue` | Technician | Ticket number, parts | Maintenance Head | Warehouses, Procurement | 2 days |
| اقتراح تكهين | `scrap_proposal` | Maintenance Head, Space Keeper | Technical report, repair history | Maintenance Head | Warehouses | 30 days |
| طلب تعديل الجدول الدراسي | `timetable_change` | Teaching staff, departments | Activity, reason, proposed slot | Department Head → Timetable Coordinator → Vice Dean for Education and Student Affairs | Faculty Council | 2 days |
| تسجيل الأوقات المتاحة للتدريس | `teaching_availability` | Teaching and assistant staff | Days and periods | Department Head | — | Term deadline |
| طلب احتياج أجهزة وتجهيزات | `equipment_need` | Departments, Space Keepers | Justification, specification, courses served | Department Council → `labs_devices_committee` → Faculty Council | Procurement | Yearly cycle |
| تسليم وتسلم مكان | `keeper_handover` | Spaces Head, Space Keeper | New keeper, date | Spaces Head; both keepers sign the ReadinessCheck | Warehouses | 5 days |

### 6. Screens
1. **My Spaces (أماكني)** — keeper's home: one large card per Space with status band, today's sessions, open faults, completeness ring showing missing data. Empty: "لم يُسند إليك مكان بعد".
2. **Space page** — vertical tabs: Overview, Contents, Today & Week, Usage, Faults & Maintenance, Safety & Readiness, QR & Door Sheet. Each field has a pencil icon; saving shows "تم الحفظ". Warehouses fields are greyed with "يُعدَّل من المخازن".
3. **Spaces home** — card wall by building and floor; filters (type, capacity, feature, free now). Empty: "لا توجد أماكن بعد — إضافة أول مكان" (form or spreadsheet import).
4. **Find-a-room wizard** — When → How many → Needs → ranked rooms with fit dot → Confirm. On clash: "القاعة محجوزة في هذا الموعد — أقرب بديل: …".
5. **Bookings inbox** — pending list with Approve / Reject / Suggest another.
6. **Report-a-fault** (phone-first, from QR) — icons, photo, send, tracking page. If an open report exists, "وأنا أيضاً" replaces the form.
7. **Maintenance board** — columns جديد، مُسند، قيد الإصلاح، في الانتظار، تم الإصلاح; cards show priority colour, SLA countdown, me-too count; multi-select assign.
8. **Ticket page** — timeline, work log, parts, cost, downtime; only actions valid for the current status appear.
9. **Preventive calendar** — month view, phone checklist. **Contracts & Warranties** — table with 90/30-day expiry badges.
10. **Timetable setup wizard** — (1) term and time grid, (2) groups and sizes, (3) activities and instructors, (4) availability, (5) missing-data list with fix links.
11. **Timetable builder** — days × periods grid with three lenses (group, room, instructor); tray of unplaced activities; «نقل إلى…» menu action with optional drag-and-drop (UX-R52); lock icon; Suggest panel (five best slots with reasons); Auto-place; conflict drawer (hard red, soft amber); undo.
12. **Review & Publish** — department sign-off list, load table against quota, approval reference, Publish.
13. **Occupancy heat-map (خريطة الإشغال)** — room × period occupancy, seat-fill, idle rooms.
14. **Plans home** — one tile per Plan kind. **Plan road** — lanes, milestone chips, KPI gauges, progress-report generator. **Capacity study** — table highlighting the limiting factor.

Every error is one plain Arabic sentence stating the cause and the fix.

### 7. Business rules
- **FAC-R1** `[LAW]` (Law 49/1972 arts. 55(7), 41(20); Executive Regulation art. 42) A TimetableVersion becomes `approved` only with every department's sign-off (Department Council decision number and date) and a Faculty Council decision number and date.
- **FAC-R2** `[DEFAULT]` With "Dean approves by council delegation" enabled, a Dean decision reference replaces the Faculty Council reference.
- **FAC-R3** `[LAW]` (Executive Regulation art. 279, as amended) Seed weekly quotas (النصاب): professor 8 hours, assistant professor 10, lecturer 12, assistant lecturer and demonstrator 14. Hours above quota are listed as excess hours (ساعات زائدة) for Financial Affairs. Excess and shortfall warn, never block. Quotas are an editable table per rank, including outside lecturers.
- **FAC-R4** `[LAW]` (Executive Regulation arts. 27, 30) The system must produce a yearly pack for `labs_devices_committee`: devices by condition, shortages, renewal and maintenance proposals, the shared-device calendar, and a draft lab budget computed from consumption per student.
- **FAC-R5** `[LAW]` (Law 182/2018 arts. 9, 62, 63) Outside repair, parts purchase and maintenance contracts exist only as referrals to Procurement; this module stores the returned order reference and cost, never thresholds. Preventive plans and expiring contracts feed Procurement's annual needs plan.
- **FAC-R6** `[DESIGN]` A Space Keeper may edit every field of own Spaces except code, type, owning Unit and Warehouses fields. Each edit is audited; a capacity or station change notifies the Spaces Head and Timetable Coordinator and recomputes fit.
- **FAC-R7** `[DESIGN]` A teaching Space cannot become `active` without `capacity_teaching` above zero, an owning Unit and a primary keeper.
- **FAC-R8** `[DESIGN]` Contents come from Warehouses custody items by location. The keeper edits only position, condition and notes, and can flag "item missing" or "item not listed" in one tap; the flag opens, from the Space page, a pre-filled Warehouses request (`loss_damage_report` for a missing item, `asset_correction` with a photo for an unlisted one), so the keeper manages everything in his place from one screen; nobody here adds or deletes an item directly.
- **FAC-R9** `[LAW]` (Labour Law 14/2025 arts. 244, 251, 253) Each Building must hold an emergency-plan file and dated evacuation drills; a ReadinessCheck in a Building without the file cannot be signed.
- **FAC-R10** `[DEFAULT]` Norm seeds from NAQAAE's indicative quantitative forms: halls 1.2–1.5 m² per student; computer labs 2 m²; applied-science labs 4 m²; lab capacity at most 50; one PC per 4 students in computing programs, per 25 elsewhere. A capacity above area ÷ norm shows a warning.
- **FAC-R11** `[DESIGN]` Hard conflicts (drop refused): same instructor, Space or overlapping StudentGroup in one period; Space not `active`; lab activity in a non-lab; instructor on approved leave. A shared course is placed once and checked against all its groups.
- **FAC-R12** `[DEFAULT]` Fit: group above 110% of `capacity_teaching` is hard; 100–110% amber; below 50% amber. Lab activity: group above `working_stations` is amber, above twice is hard.
- **FAC-R13** `[DESIGN]` Soft conflicts: availability preferences, level free day, more than 2 gaps or 6 teaching periods a day, building change between consecutive periods, Friday-prayer window, required software absent.
- **FAC-R14** `[DESIGN]` Auto-place never moves locked placements, returns each unplaced activity with its blocking reason, and is undone in one step. A version cannot leave `draft` with a hard conflict or an unplaced activity not marked "no room needed".
- **FAC-R15** `[DESIGN]` After publication the Coordinator may change a room only; any other change needs `timetable_change`. Each change raises the revision and notifies affected groups and instructors.
- **FAC-R16** `[DEFAULT]` Teaching days of the TimeGrid are Saturday–Thursday, Saturday switchable; the administrative working week used for SLAs stays the organization calendar (REQ-R5). A TimeProfile changes clock times only.
- **FAC-R17** `[DEFAULT]` Ticket priority — first response / fix: urgent (safety or blocks teaching) 1 hour / 1 working day; high 4 hours / 3 days; normal 1 day / 7 days; low 3 days / 30 days. The SLA clock pauses in `waiting`; downtime does not.
- **FAC-R18** `[DESIGN]` Precedence in a Space: exam blocks, then published placements, then bookings. Relocation suggestions never displace an approved booking.
- **FAC-R19** `[DEFAULT]` Recurring bookings end with the term. An unanswered booking passes after 1 working day to the backup keeper, then the Spaces Head. Where check-in is required, no check-in 20 minutes after start sets `no_show`; elsewhere `in_use` and `completed` follow the clock.
- **FAC-R20** `[DESIGN]` A blocks-use flag takes effect only when the Space Keeper, Spaces Head or Maintenance Head confirms it: the Space becomes `out_of_service` until the ticket is `fixed`. Item tickets set the SpaceItem `faulty` and reduce `working_stations`.
- **FAC-R21** `[DESIGN]` A report on the same target and sector within 7 days joins the open ticket as me-too. Guests give name and mobile; rate limits are the engine's (REQ-R25: 3 per device and 10 per QR per hour).
- **FAC-R22** `[DESIGN]` `fixed` becomes `closed` on reporter confirmation or after 3 days of silence; reopening is allowed for 7 days.
- **FAC-R23** `[DESIGN]` `cannot_repair` requires a technical report and closes only when a `scrap_proposal` or `equipment_need` is raised; the item leaves contents only when Warehouses records the write-off.
- **FAC-R24** `[DEFAULT]` A ReadinessCheck for every teaching Space is due 7 days before term; each "not OK" line creates a ticket. Alerts fire when a Building has no drill for 12 months or an extinguisher expires within 30 days.
- **FAC-R25** `[DESIGN]` `keeper_handover` creates a Warehouses custody transfer and a ReadinessCheck signed by both keepers; until completion the Spaces Head is acting keeper.
- **FAC-R26** `[DEFAULT]` An initiative needs a responsible Unit, dates, cost and at least one KPI; progress reports are due twice a year; an unfinished initiative past its end date shows `late`.
- **FAC-R27** `[DEFAULT]` Quality-standard tags point to Standards of the Quality chapter's StandardSet (the only place standards are seeded); no standards list is kept here.

### 8. Integrations and notifications
- **Warehouses** — in: custody items by location, transfers, write-offs. Out: condition changes, parts-issue requests (إذن صرف), scrap proposals, missing-item flags, handover transfers. The fault button on Warehouses' asset card opens `fault_report`.
- **Procurement** — out: outside-repair and equipment-need referrals, yearly maintenance needs. In: order reference, vendor, cost, warranty terms.
- **Examinations** — out: Spaces with `capacity_exam` and status. In: exam blocks.
- **Registration and Student Affairs** — in: expected and enrolled group sizes. Out: published placements as section time, room and seat limit.
- **Staff Affairs** — in: ranks, leaves, retirements. **Financial Affairs** — out: excess-hours statement. **Quality Assurance Unit** — out: dated evidence by standard tag. **Existing NextBrain timetable views** — published placements are their single source once a TimetableVersion is `published` for the term; until then, and with the flag off, they keep showing the existing timetable data, which the setup wizard imports as locked placements of the first draft.
- **Clearance** — Spaces & Labs sets its ClearanceLine in Student Affairs' `student_clearance` automatically: `cleared` unless an open `device_session` names the student.
- **Notifications** — booking decisions; ticket status to reporter and me-too users; Space out of service to affected instructors and groups; SLA breach to the Maintenance Head, then the Supervising Position of the Unit's lane (the Faculty Secretary for `maintenance` by default); contract, warranty, licence, extinguisher and drill alerts; timetable published or changed; initiative late.

### 9. Reports, KPIs and printable documents
KPIs: room occupancy %, seat-fill %, students per working PC, no-show rate; tickets opened and closed, mean time to repair, SLA compliance %, downtime per Space and device, cost by sector, preventive completion %; post-publication changes, load against quota; initiatives on time %, KPIs on target.

Printables: الجدول الدراسي المعتمد (per level, instructor, room); بيان الأعباء التدريسية والساعات الزائدة; بطاقة المكان وجدول الباب (with QR); سجل استخدام المعمل; بيان محتويات المعمل; قائمة فحص الجاهزية; محضر تسليم وتسلم مكان; بلاغ عطل / أمر شغل صيانة; تقرير فني عن جهاز; مذكرة اقتراح تكهين; خطة الصيانة الدورية; بيان عقود الصيانة والضمان; التقرير السنوي للجنة المختبرات والأجهزة العلمية; تقرير متابعة الخطة التنفيذية; دراسة الطاقة الاستيعابية; خطة احتياجات أعضاء هيئة التدريس والهيئة المعاونة.

### 10. Edge cases and acceptance criteria
- **FAC-AC1** Given a Space with no primary keeper, when the Spaces Head sets it `active`, then saving is refused and the keeper field is highlighted.
- **FAC-AC2** Given a keeper who changes `capacity_teaching` from 40 to 30, then the audit shows both values and placements with groups above 33 turn red.
- **FAC-AC3** Given a lab with 22 working stations, when a 28-student lab group is dropped on it, then the placement is accepted with an amber dot reading "28 طالباً / 22 جهازاً".
- **FAC-AC4** Given an instructor placed on Sunday period 2, when another of their activities is dropped there, then the drop is refused and the message names both activities.
- **FAC-AC5** Given 40 unplaced and 12 locked activities, when Auto-place runs, then locked placements are unchanged, no hard conflict exists, and every remaining activity shows a reason.
- **FAC-AC6** Given a version lacking the Faculty Council decision number, when Approve is pressed, then approval is blocked.
- **FAC-AC7** Given a professor with 10 placed hours, then the load table shows quota 8, excess 2, and the version can still be approved.
- **FAC-AC8** Given a published timetable, when a keeper confirms a blocking ticket for Hall 3, then its card turns red, affected instructors are notified, and each affected lecture lists up to three free fitting rooms.
- **FAC-AC9** Given a guest's blocking report not yet confirmed, then the Space stays `active`.
- **FAC-AC10** Given a second report on the same projector and sector within 7 days, then no new ticket is created and the me-too count rises by one.
- **FAC-AC11** Given a check-in Space and an approved booking with no check-in 20 minutes after start, then the booking becomes `no_show` and the card shows free.
- **FAC-AC12** Given a Ramadan TimeProfile, when a week inside its dates is opened, then periods show the profile's clock times and no placement has changed.
- **FAC-AC13** Given an exam block from Examinations, when a user books that hall, then the booking is refused.
- **FAC-AC14** Given a Building without an emergency-plan file, when a keeper signs a ReadinessCheck there, then signing is refused.
- **FAC-AC15** Given an initiative past its end date and not `done`, then it shows `late` and its Unit Head is notified.

### 11. Glossary
| Arabic | Key | Meaning |
|---|---|---|
| مدرج / قاعة / معمل | `lecture_hall` / `classroom` / `computer_lab`, `specialised_lab` | Space types |
| مسؤول المكان (أمين المعمل) | `space_keeper` | Employee responsible for a Space and its contents |
| لجنة المختبرات والأجهزة العلمية | `labs_devices_committee` | Faculty Council technical committee |
| بلاغ عطل | `fault_report` | Fault ticket |
| تكهين | `scrap_proposal` | Proposal to write off an unusable item |
| شعبة / مجموعة عملي | `section` / `lab_group` | Student sub-groups |
| النصاب التدريسي / ساعات زائدة | `quota` / `excess_hours` | Weekly teaching hours by rank / hours above them |
| الطاقة الاستيعابية | `capacity_study` | Maximum students the resources can serve |
| الخطة الاستراتيجية / التنفيذية | `strategic` / `executive` | Long-range plan and its yearly action plan |

### 12. Assumptions to confirm with the faculty
1. Art. 279 fixes the hours above which extra remuneration is due; the faculty confirms these are its working quotas, how lab hours are weighted, and the quota for outside lecturers.
2. Whether the Faculty Council has delegated timetable approval to the Dean (FAC-R2).
3. Labour Law 14/2025 Book Four is read as covering the faculty (art. 244: all workplaces "whatever their type or affiliation"); the university safety office confirms drill frequency.
4. NAQAAE announced its 2026 edition (7 standards, 49 indicators) in November 2026; indicator texts and effective date were not yet published.
5. NAQAAE norms are guidance; a sector standard may set a smaller lab group.
6. Working week, Ramadan times, the staff-needs horizon (seed: 5 years) and the capacity formula (minimum across seats, lab places, PCs and staff) are faculty settings.
7. Supervisors follow the Unit Template Catalog (Faculty Secretary for Maintenance); the faculty may change them in the Organization Setup Wizard.

---

## B9 — Student Life, Medical, Graduates, Community Service, Green Office, Crisis Management and Protected Support Units (رعاية الشباب والتكافل — العيادة الطبية — الخريجون والتدريب الميداني — خدمة المجتمع وتنمية البيئة — المكتب الأخضر — إدارة الأزمات والكوارث — دعم الطلاب ذوي الإعاقة ومناهضة العنف)

### 1. Purpose and real-world context
This chapter adds the variable modules of ten Unit Templates; each keeps the fixed Unit skeleton and receives all work through the Unified Request Engine. Catalog keys: `youth_welfare`, `student_union`, `medical_clinic`, `alumni`, `field_training`, `community_service`, `green_office`, `crisis_management`, `disability_support`, `anti_violence`.

Legal frame. Student unions: Prime Minister Decree 2523/2017 (student-union part of the Executive Regulation of Law 49/1972, arts. 318–354) and the unions' Financial and Administrative Regulation (ministerial, published February 2019). Solidarity Fund (صندوق التكافل الاجتماعي): a university fund with faculty sub-committees, under the Central Fund regulation cited by universities as Decree 968/1982. Student health: care is owed by the university's Medical Administration (الإدارة الطبية) and student hospital under the Executive Regulation's student-services chapter; school insurance (Law 99/1992) stops at secondary school and Universal Health Insurance (Law 2/2018) covers only some governorates. Privacy: Law 151/2020 and its Executive Regulation (Ministerial Decree 816/2025; one-year grace ended about 1 November 2026). Disability: Law 10/2018 and PM Decree 2733/2018. Crisis: PM Decree 1537/2009 (national committee; secretariat at the Cabinet's IDSC). No national instrument mandates a faculty Green Office or anti-violence unit: both spread by university decisions (Cairo University faculty Green Offices since 2021; anti-harassment policy 2014, then National Council for Women guide 2019).

Pain points: social research repeated on paper yearly; no participation history; medical reports photocopied through many hands; alumni data decays; accreditation evidence assembled by hand; incidents reported by personal phone.

### 2. Signature ideas
- **Activity Passport (جواز الأنشطة):** one page per union committee; each attended event adds a stamp by QR check-in; prints as an official record and feeds candidacy checks.
- **Minimal Health Card (البطاقة الصحية):** every student has one, holding fitness status and an emergency contact only; anything more is optional, consented and locked.
- **Outcome, not diagnosis:** other units receive only "fit", "excuse medically supported" or "arrangements: +25% time, ground floor"; the report never leaves its unit.
- **Solidarity pre-check (هل أستحق الدعم؟) and carry-forward research:** four questions give "likely / needs review" plus the document list; next year the student confirms "لا تغيير" and the specialist sees only differences.
- **One-tap emergency report (بلاغ طارئ):** a red tile; choose an icon, confirm location, send.
- **Green scoreboard (لوحة الكلية الخضراء):** a tree whose leaves fill as monthly readings beat last year's.
- **Evidence pack (ملف الاعتماد):** one click exports each unit's statistics mapped to accreditation indicators through the Quality chapter's EvidenceRules (no separate mapping is kept).
- **One Partner Organization registry** shared by employers, training hosts and agreement parties.

### 3. Roles and permissions
Engine roles (Applicant, Unit Member, Unit Head) apply; the table adds area roles. "VDE" = Vice Dean for Education and Student Affairs (وكيل الكلية لشؤون التعليم والطلاب); "VDC" = Vice Dean for Community Service and Environment (وكيل الكلية لشؤون خدمة المجتمع وتنمية البيئة).

| Role | Can view | Can do | Delegable by unit head |
|---|---|---|---|
| VDE | Clusters youth, training, disability: all `open`/`restricted` data; `vault` counts | Approve activities, trips, election calendar, solidarity decisions; chair solidarity committee | — (position) |
| VDC | Alumni, community, green, crisis, clinic, anti-violence; `vault` counts | Approve community plan and agreements; launch broadcast | — (position) |
| Youth Welfare specialist (أخصائي رعاية الشباب) | Events, families, elections, solidarity files | Manage events, check-in, voter roll; conduct social research | Yes, except social research |
| Election committee (لجنة الإشراف على الانتخابات), formed yearly by the Dean | Candidates, automatic checks, objections, turnout | Decide candidacy and objections; sign results | No |
| Solidarity committee member | Application summaries during a session, name hidden | Vote | No |
| Union officer (student) | Own committee's events, members, budget | Propose events, check-in | No |
| Clinic doctor / nurse (طبيب/ممرض العيادة) | Health Cards and clinic `vault` records | Record exam results, visits, referrals, medical opinions | No |
| Alumni officer; Training coordinator; Academic supervisor | Own module; supervisors only their trainees | Manage surveys, postings, placements, grades | Yes |
| Green officer; Crisis duty officer (مسؤول النوبتجية) | Readings, initiatives; incidents, plans | Enter readings; acknowledge incidents, broadcast, log drills | Yes |
| Disability coordinator (منسق ذوي الهمم) | Own `vault` profiles | Issue Accommodation Cards | No |
| Anti-violence representative (ممثل الوحدة) | Only cases naming them | Intake, triage, refer | No |
| Dean | Everything non-`vault`; `vault` counts | Break-glass on clinic and disability records with written reason; chairs crisis committee | — |

### 4. Data entities and state machines
**Sensitivity.** This chapter defines no privacy mechanism. Every entity and field below carries the platform-wide Sensitivity Level of the shared engine chapter — `open` (عام), `restricted` (مقيَّد), `vault` (سري للغاية) — and relies on that chapter's AccessLog, ConsentRecord, break-glass, BreachRecord, RetentionRule and DataSubjectRequest. If that chapter names a level differently, its name prevails. Defaults: `restricted` = social research, income, employment details, accommodation arrangements; `vault` = clinical data, disability evidence, confidential cases.

**Status labels of this chapter's domain records (Requests keep the engine's labels):** draft مسودة؛ submitted مقدَّم؛ returned مُعاد للاستيفاء؛ approved معتمد؛ rejected مرفوض؛ active نشط؛ frozen مجمَّد؛ dissolved منحلّ؛ cancelled ملغى؛ closed مغلق؛ expired منتهٍ؛ appealed متظلَّم منه؛ disbursed تم الصرف؛ fit لائق؛ fit_with_note لائق بملاحظة؛ referred محوَّل؛ unfit غير لائق؛ supported مؤيَّد طبياً؛ graded تم الرصد؛ reported تم الإبلاغ؛ acknowledged تم الاستلام؛ responding جارٍ التعامل؛ contained تمت السيطرة؛ false_alarm بلاغ غير صحيح. Other statuses take the engine's labels.

- **ActivityCommittee** (seed 7, editable). **StudentFamily**: name, pioneer (رائد الأسرة, a staff member), founders, bylaws file, year; `draft→submitted→returned→submitted`; `submitted→approved→active→frozen→active`; `active|frozen→dissolved`; `submitted→rejected`. Lapses to `frozen` if not renewed yearly.
- **ActivityEvent**: type (seminar, competition, trip, camp, festival, convoy), organiser, dates, venue, capacity, fee, budget lines, supervisor; `draft→review→approved→open_for_signup→held→closed`; `cancelled` from any state before `held`. **Participation**: person, event, role, check-in time. The Activity Passport is a view over Participation, not a separate record; convoys, awareness days and drills reuse ActivityEvent and so stamp it too. **ActivityBudget**: year, committee; a per-committee view of a Financial Affairs BudgetLine on the union's `special_fund` wallet — allocated, committed and spent are read from there, never stored here.
- **ElectionCycle**: year, stage calendar, voter roll, candidates, objections, turnout per study year, results, appointments; `planned→candidacy→objections→final_list→campaign→voting→announced→archived`; `voting→rerun→announced` (quorum missed); `rerun→appointment→announced`; `candidacy→appointment` (no candidates). **UnionMembership**: person, post, committee, term, absences, end reason.
- **SolidarityApplication**: aid type, structured social research (household, income sources, housing, special cases), documents, recommendation, decision, amount, disbursement mode (fee offset, cash, in-kind, device); `draft→submitted→documents_check→social_research→committee→approved|partially_approved|rejected`; `documents_check→returned→submitted`; `approved|partially_approved→disbursement_ordered→disbursed→closed`; `rejected→appealed→committee` (once) or `rejected→closed`. **SolidaritySession**: a Session of the solidarity committee, which is created as a custom `committee` Unit under `youth_welfare`; attendance, quorum, CouncilDecisions and Minutes are the Councils module's, and only the name-hidden application view is added here.
- **HealthCard** (one per student): exam status (`not_booked→booked→examined→fit|fit_with_note|referred`; `referred→fit|fit_with_note|unfit`), exam date, emergency contact — `restricted`; optional blood group, allergies, chronic conditions — `vault`, each with a ConsentRecord. **ClinicVisit** (`vault`): date, category, action. **MedicalReferral**: destination, `issued→attended|expired`. **MedicalOpinion**: linked `exam_excuse` request or Examinations' `special_committee` request, certificate (`vault`), result `supported|not_supported`.
- **PartnerOrganization**: name, sector, city, contacts, roles (employer, training host, agreement party), `pending→verified→inactive`. **AlumniProfile** (a Person 360 section): programme, graduation year, contacts, directory consent. **EmploymentRecord**: organisation, title, start/end, source. **SurveyCampaign/Response** (a campaign of the Quality chapter's Survey entity under REQ-R35, not a second survey tool), **JobPosting** (`pending→published→expired|withdrawn`).
- **TrainingCycle**: year, required hours, grading weights. **TrainingPlacement**: student, host, supervisors, dates; `requested→approved→in_progress→completed→graded`; `requested→rejected`; `in_progress→withdrawn|failed`. **LogbookEntry**, **HostEvaluation**.
- **CommunityPlan** → **PlanActivity** (target, indicator, owner, quarter, actual, beneficiaries, evidence). **Agreement** (the only Agreement entity; `kind` = `community` | `academic`, the latter used by Cultural Relations): `draft→legal_review→council→signed→active→expired`; `legal_review|council→rejected`; renewal creates a new linked Agreement.
- **GreenReading**: building, meter (electricity, water, paper, waste, fuel), month, value, source document. **GreenInitiative**: `proposed→approved→running→done`; `proposed→declined`.
- **RiskItem**: hazard, location, likelihood, impact, score, controls, owner, review date. **EmergencyPlan** (versioned; floor maps, exits, assembly points). **Drill**. **Incident** (an emergency incident; exam-day incidents are the Control chapter's ExamIncident): `reported→acknowledged→responding→contained→closed→reviewed`; `reported|acknowledged→false_alarm`. **BroadcastAlert**: template, audience, acknowledgements, all-clear time.
- **AccommodationProfile** (`vault` evidence; `restricted` arrangements): categories, approved arrangements, validity; `requested→approved→active→expired→active` (re-confirmed); `requested→rejected`. **ConfidentialCase** (`vault`): category, channel, reporter (may be anonymous), route (informal/formal), risk level, actions, access list; `received→triage→support_plan→informal_resolution|referred_to_university→follow_up→closed`; `triage→closed` with a recorded reason.

### 5. Services and request types
SLAs are `[DEFAULT]`, in working days.

| Arabic name | Key | Who can apply | Required documents | Workflow and approvers | Referral targets | SLA |
|---|---|---|---|---|---|---|
| تسجيل أو تجديد أسرة طلابية | `family_registration` | Undergraduates | Bylaws, members list, pioneer's consent | Specialist → head → VDE | — | 10 |
| طلب إقامة نشاط | `activity_approval` | Union officer, family, staff | Programme, budget | Head → VDE | Financial Affairs (advance) | 7 |
| طلب تنظيم رحلة أو معسكر | `trip_approval` | Same | Itinerary, participants, supervisor, transport quote | Head → VDE → Dean | Financial Affairs; Crisis unit informed | 10 |
| الاشتراك في نشاط | `activity_signup` | Students | — (any fee is an engine FeeHook) | Automatic to capacity, then waiting list | — | instant |
| الترشح لانتخابات اتحاد الطلاب | `union_candidacy` | Undergraduates | Form; automatic checks | Election committee | Student Affairs, student discipline (yes/no answers) | calendar |
| طعن انتخابي | `election_objection` | Anyone with an interest | Written statement | Election committee, reasoned decision | Higher election committee | 1 |
| طلب دعم من صندوق التكافل | `solidarity_aid` | Undergraduates (postgraduates by setting) | Per aid type | Specialist → committee → VDE | Financial Affairs; university fund | 15 |
| تظلم من قرار التكافل | `solidarity_appeal` | Applicant | New evidence | VDE → committee (final) | — | 10 |
| إفادة مشاركة في الأنشطة | `activity_record` | Students, alumni | — | Automatic from passport; head signs | — | 2 |
| حجز الكشف الطبي للمستجدين | `new_student_exam` | New students | National ID, nomination card, photos, printed form | Slot booking → clinic records result | Student Affairs (status only) | slot |
| الرأي الطبي في عذر مرضي | step of `exam_excuse` (owned by Student Affairs) | — | Certificate (`vault`) | Doctor or medical-excuse committee | Back to Student Affairs → Faculty Council → Control | 3 |
| تحويل طبي | `medical_referral` | Students, staff | — | Doctor issues | Student hospital | same day |
| تحديث بيانات خريج / بطاقة خريج | `alumni_update` | Alumni | Photo | Alumni officer | Student Affairs for graduation documents | 3 |
| إعلان وظيفة أو تدريب | `job_posting` | External | Organisation data | Alumni officer verifies partner | — | 2 |
| اعتماد جهة تدريب | `training_placement` | Undergraduates | Acceptance letter if self-arranged | Coordinator → department head | Department council | 5 |
| خطاب موجه لجهة التدريب | `training_letter` | Undergraduates | — | Coordinator → VDE signs | — | 2 |
| تظلم من تقييم التدريب | `training_appeal` | Undergraduates | Statement | Coordinator → department council | — | 7 |
| مقترح نشاط مجتمعي أو قافلة | `community_activity` | Staff, students | Plan | Community office → VDC | `community_environment_committee`; Financial Affairs | 7 |
| مقترح بروتوكول تعاون | `cooperation_agreement` | Staff, external | Draft | Community office → Legal Affairs | Faculty Council | 30 |
| مبادرة خضراء | `green_initiative` | Anyone | Description | Green officer → VDC | — | 7 |
| بلاغ هدر | `waste_report` | Anyone | Photo, location | Green officer | Maintenance | 5 |
| بلاغ طارئ | `emergency_report` | Anyone | None | Duty officer acknowledges → Incident | Security, Maintenance, Clinic | 5 minutes |
| ملاحظة سلامة | `hazard_report` | Anyone | Photo optional | Crisis unit → RiskItem | Maintenance | 3 |
| طلب تيسيرات | `exam_accommodation` | Students | Integrated Services Card or medical report | Coordinator → VDE | Examinations unit (arrangements only) | 7 |
| بلاغ أو طلب دعم سري | `confidential_report` | Anyone, anonymously too | None | Representative triage | University anti-violence unit | 1 |

### 6. Screens
Every unit opens on the standard skeleton; these are the variable tiles.
- **Youth Welfare home:** tiles — التقويم، الأسر، الاتحاد والانتخابات، جواز الأنشطة، التكافل، الميزانية. *Event wizard* in five steps (what, when/where, who, money, review). *Check-in*: large QR plus name search; a student already checked in sees "تم تسجيل حضورك". *Elections*: horizontal stage roadmap, checklist per stage, turnout meter per study year with the quorum line, results sheet. *Solidarity*: applicant wizard opening with the pre-check; staff stage board of at most five grouped columns (UX-R12); session screen showing one application at a time with decide buttons and auto-drafted minutes. Empty state: "لا توجد طلبات — فتح باب التقديم". Error: missing document named in plain words.
- **Clinic:** today's queue; Health Card as one card without tabs; exam-slot calendar; medical-opinion list. Non-clinic viewers see "بيانات طبية محمية" and nothing else. Empty queue: "لا توجد حجوزات اليوم".
- **Graduates:** one shelf per graduation year; career map (aggregated); survey builder with three seeded templates; job board. Empty shelf: "لم تُستورد دفعة بعد".
- **Field training:** cycle wizard; placement table with multi-select bulk assign; weekly logbook of three fields; host evaluation by one-time link; grade sheet with "إرسال للكنترول".
- **Community:** plan as a quarter grid with coloured progress; agreements with expiry badges; convoy sheet (place, services, beneficiaries, photos).
- **Green Office:** tree scoreboard; monthly form with one number per meter beside last month's; initiatives list. Missing month shows grey.
- **Crisis:** the red tile "بلاغ طارئ" sits on every user's home; red-button page; live incident board; 5×5 risk matrix; plan viewer with floor maps; drill log; emergency contacts. No connection: the page shows the phone numbers.
- **Protected Support:** list of only the viewer's cases; case page with timeline and access list; Accommodation Card editor (pick-list, no diagnosis field); a quick-hide button on intake. Empty state: "لا توجد حالات مسندة إليك".

### 7. Business rules
- **SLC-R1 [LAW]** Candidacy requires all eight conditions of art. 324 (Decree 2523/2017): Egyptian; good conduct; not repeating the year (year and semester systems); credit-hour students not repeating and with at most two failed courses last year; documented activity in the committee's field, except first-year students; no penalty under items 5–13 of art. 126; no felony or custodial sentence for a dishonourable offence unless rehabilitated; no membership of an unlawful entity. The system auto-checks nationality, repeat status, failed courses, activity and penalties, and records a signed declaration for the rest.
- **SLC-R2 [LAW]** An election in a study year is valid with an absolute majority of eligible voters; otherwise it is re-run next day needing 20% or 1,000 voters, whichever is lower; otherwise the competent authority appoints (art. 329).
- **SLC-R3 [LAW]** No candidates → appointment from eligible students (art. 348); if no student with a disability sits on the council, one is appointed on its nomination with full rights (art. 349).
- **SLC-R4 [LAW]** Membership ends after three consecutive or five non-consecutive unexcused absences (art. 332); a vacated president, deputy, secretary or assistant post is refilled by election within 15 days (art. 333). The system counts and alerts; a human confirms.
- **SLC-R5 [LAW]** Objections are filed on the first working day after the candidate list is published and decided, with reasons, the next day; appeal lies to the higher committee (Financial and Administrative Regulation, art. 17).
- **SLC-R6 [LAW]** The union fee is 3% of tuition fees, minimum EGP 20, non-waivable, split 70% faculty union / 30% university union (same regulation, art. 28); the split feeds ActivityBudget and both percentages are settings.
- **SLC-R7 [DEFAULT]** Seven committees; elections in the first semester on a calendar entered yearly; seats per committee per study year = 2; voter = enrolled undergraduate of that year; family-creation rules are set by the families committee (art. 338) as an editable checklist (seed: 20 members, one pioneer, yearly renewal).
- **SLC-R8 [DESIGN]** Voting stays on paper; the platform manages rolls, candidates, turnout and results.
- **SLC-R9 [DEFAULT]** Off-campus or overnight events need Dean approval, a named staff supervisor and a participants list before sign-up opens.
- **SLC-R10 [DESIGN]** An event cannot close without a report and financial settlement; an unsettled advance blocks that organiser's next advance.
- **SLC-R11 [DEFAULT]** Solidarity seeds: applicant Egyptian, not repeating, no disciplinary penalty, family income under the board's ceiling; one tuition aid per student per year; decision within 30 calendar days; device aid = half from the Medical Administration and the remainder from the Fund, on the lowest of three quotes. All editable.
- **SLC-R12 [DESIGN]** The pre-check never blocks submission; decisions are taken only in a recorded session with quorum (default: majority); the committee view hides name and photo, and each reveal is logged.
- **SLC-R13 [LAW]** Health, financial and children's data are sensitive (Law 151/2020, art. 1); processing needs written explicit consent unless a law permits it (art. 12): every optional Health Card field, social-research form and disability report stores a ConsentRecord or a cited legal basis, and saving is refused without one.
- **SLC-R14 [LAW]** Withdrawing consent (art. 2) deletes the optional health fields within one day and keeps exam status.
- **SLC-R15 [DESIGN]** The faculty keeps no medical file: the Health Card holds only the section 4 fields; the full record stays with the university Medical Administration.
- **SLC-R16 [DEFAULT]** A student under 18 needs a guardian's consent record for optional health data.
- **SLC-R17 [DEFAULT]** Completing enrolment requires exam status `fit` or `fit_with_note`; Student Affairs sees the status only.
- **SLC-R18 [LAW]** Absence from an exam for a compelling excuse accepted by the Faculty Council is not a failure (Executive Regulation of Law 49/1972, art. 80); the numerical cap in that article was struck down (Supreme Constitutional Court, case 297/25, 13 February 2005), so the system must never auto-reject by count; it shows the student's previous excuses to the council.
- **SLC-R19 [DEFAULT]** A certificate issued abroad needs attestation by the Egyptian embassy's doctor.
- **SLC-R20 [DESIGN]** Control receives excuse outcome and exam list only; Examinations receives arrangements only.
- **SLC-R21 [LAW]** A student with a disability may have a companion (مرافق) in exams (PM Decree 2733/2018, art. 21); the pick-list must offer at least extra time, enlarged print, reader, scribe, sign-language interpreter, and electronic, Braille or oral format (art. 36), without altering exam content (art. 40).
- **SLC-R22 [DEFAULT]** Accommodation profiles are re-confirmed each term; extra time defaults to 25%.
- **SLC-R23 [DESIGN]** `vault` records: per-record access list; no export; neutral notifications ("لديك رسالة جديدة"); excluded from global search. Break-glass is unavailable on ConfidentialCase. When the engine's RetentionRule expires a `vault` record it is anonymised and only counts remain.
- **SLC-R24 [DESIGN]** Anonymous confidential reports get a follow-up code. The representative refers formal complaints to the university unit and cannot close them locally; "immediate danger" alerts the duty officer without case details.
- **SLC-R25 [DESIGN]** Alumni appear in directory or map only with consent; groups under five show as aggregates.
- **SLC-R26 [DEFAULT]** Training grade = weighted logbook, host evaluation, academic supervisor and report; grades lock when sent to Control. A host link is the engine's SecureLink (single use), its expiry set to 14 days for this type instead of the 7-day default.
- **SLC-R27 [DEFAULT]** Green readings are monthly per building; a missing month is grey, never zero.
- **SLC-R28 [DEFAULT]** Risk items are reviewed every six months; one evacuation drill a year; first-aid training every six months; seeded numbers 122 police, 123 ambulance, 180 fire.
- **SLC-R29 [DESIGN]** Only the duty officer, a Vice Dean or the Dean may broadcast; an alert stays open until an "all clear" (انتهاء الطوارئ) is sent.
- **SLC-R30 [DEFAULT]** Agreements alert 90 days before expiry.

### 8. Integrations and notifications
- **Student Affairs:** sends enrolment status, study year, repeat flag and fee status (candidacy, voter roll, solidarity); receives exam status and medical opinions; its fee-relief requests arrive as `solidarity_aid`; its graduation list creates AlumniProfiles; graduation documents remain its service.
- **Financial Affairs:** activity advances and settlements; solidarity disbursement orders (the fee account shows "دعم تكافل", never the research); union-fee split.
- **Clearance:** Youth Welfare sets its ClearanceLine in Student Affairs' `student_clearance` automatically: `has_dues` only while the student holds an unsettled activity advance (SLC-R10).
- **Control and Examinations:** excuse outcomes; arrangements on committee lists; training grades.
- **Legal Affairs / student discipline:** yes/no penalty check; agreements; formal complaints through the university unit.
- **Quality unit:** evidence pack. **Maintenance and Security:** hazard, waste and emergency reports. **Councils:** agreements and the community plan enter as agenda items.
- **Notifications:** the applicant at every status change on the tracking timeline; participants one day before an event; the VDE when a solidarity session is ready; the unit head and the data subject on any break-glass; the Dean and VDC on every acknowledged Incident; unit heads on renewal and expiry alerts; emergency broadcasts on every available channel with acknowledgement; breach suspicion opens the engine's BreachRecord (72-hour clock, Law 151/2020 art. 7).

### 9. Reports, KPIs and printable documents
KPIs: participation rate per committee; budget execution; solidarity beneficiaries, amounts and decision time; exam completion; excuses per term; survey response, employment within 6 and 12 months, employer satisfaction; placements per host and completion; plan achievement and beneficiaries; consumption per student against last year (grouped by the seven UI GreenMetric 2026 categories); drills, evacuation time, incident closure time; accommodations delivered; confidential cases by category (counts only).

Documents: استمارة البحث الاجتماعي؛ محضر لجنة التكافل؛ إذن صرف دعم؛ كشف الناخبين؛ استمارة الترشح؛ محضر الفرز وإعلان النتيجة؛ طلب إقامة نشاط؛ كشف المشاركين؛ سجل الأنشطة الطلابية؛ بطاقة الكشف الطبي؛ خطاب تحويل طبي؛ مذكرة الرأي الطبي؛ بطاقة الخريج؛ خطاب التدريب؛ سجل التدريب؛ نموذج تقييم جهة التدريب؛ كشف درجات التدريب؛ الخطة السنوية لخدمة المجتمع؛ تقرير الإنجاز؛ بروتوكول تعاون؛ تقرير المكتب الأخضر؛ سجل المخاطر؛ خطة الإخلاء؛ تقرير تجربة إخلاء؛ تقرير حادث؛ بطاقة التيسيرات.

### 10. Edge cases and acceptance criteria
- **SLC-AC1** Given turnout below an absolute majority in study year 2, when voting closes, then a next-day re-run with the 20%-or-1,000 threshold is scheduled; if unmet again, an appointment task opens for the competent authority.
- **SLC-AC2** Given a candidate repeating the year, when candidacy is submitted, then the checklist shows that failed condition and the committee must record a reasoned decision.
- **SLC-AC3** Given a second-year candidate with no passport stamp in the committee's field, then the activity condition fails; given a first-year candidate, it is skipped.
- **SLC-AC4** Given a member's third consecutive unexcused absence, then the head gets a lapse alert and, on confirmation for a post-holder, a 15-day election countdown starts.
- **SLC-AC5** Given a trip without Dean approval, when sign-up is attempted, then it is blocked and the missing step is named.
- **SLC-AC6** Given a renewed solidarity application marked "لا تغيير", then last year's research is copied and the specialist sees no differences.
- **SLC-AC7** Given approval as fee offset, then Financial Affairs receives an order and the fee account shows "دعم تكافل" only.
- **SLC-AC8** Given a student with two earlier accepted excuses, when a third is filed, then it is accepted for review and the council screen shows the count.
- **SLC-AC9** Given a Control user opening an accepted excuse, then only outcome, exams and decision number appear.
- **SLC-AC10** Given a Dean opening the clinic list, then only counts show; break-glass demands a reason and notifies the unit head, the DPO and the student; on a ConfidentialCase no break-glass is offered.
- **SLC-AC11** Given an anonymous report, when the reporter returns with the code, then they read replies and add information without logging in.
- **SLC-AC12** Given an accommodation approved after seating lists were printed, then Examinations gets an urgent task and the list is regenerated.
- **SLC-AC13** Given a student who withdraws health consent, then optional fields are deleted and exam status remains.
- **SLC-AC14** Given an attempt to save an allergy without a ConsentRecord, then saving is refused with the consent step shown.
- **SLC-AC15** Given a host who never opens the link, then the coordinator may enter a scanned paper evaluation with a reason.
- **SLC-AC16** Given two emergency reports from one location within 10 minutes, then the board offers to merge them; a report without location still alerts the duty officer.
- **SLC-AC17** Given a graduate refusing directory consent, then they count in statistics and never appear on map or directory.
- **SLC-AC18** Given no reading for March, then the scoreboard shows grey for March and excludes it from comparison.

### 11. Glossary
رعاية الشباب → `youth_welfare` → activities, union secretariat and solidarity. اللائحة الطلابية → `student_regulation` → Decree 2523/2017 rules. أسرة طلابية → `student_family` → registered activity group. رائد الأسرة → `family_pioneer` → supervising staff member. الجوالة → `rovers` → scouting. صندوق التكافل الاجتماعي → `solidarity_fund` → student aid fund. بحث اجتماعي → `social_research` → household means assessment. الإدارة الطبية → `medical_administration` → university health service. العيادة الطبية → `medical_clinic` → faculty clinic. البطاقة الصحية → `health_card` → minimal per-student health record. تحويل طبي → `medical_referral`. عذر مرضي → `medical_excuse` → medical ground of `exam_excuse`. وحدة متابعة الخريجين → `alumni`. التدريب الميداني → `field_training`. جهة التدريب → `training_host`. قافلة → `convoy` → outreach visit. بروتوكول تعاون → `cooperation_agreement`. المكتب الأخضر → `green_office` → sustainability office. خطة الإخلاء → `evacuation_plan`. تجربة إخلاء → `drill`. سجل المخاطر → `risk_register`. مسؤول النوبتجية → `duty_officer`. ذوو الهمم → `students_with_disabilities`. بطاقة التيسيرات → `accommodation_card`. مرافق → `companion` → helper or scribe in exams. بلاغ سري → `confidential_report`.

### 12. Assumptions to confirm with the faculty
1. **Medical data.** Every student has a Health Card, limited to exam status and an emergency contact; other health data is optional, consented and clinic-only. Confirm the university Medical Administration will enter or send exam results.
2. Whether the university holds a Data Protection Center licence and a registered officer, or relies on the "processing under a legal provision" exclusion (Law 151/2020, issuing art. 3) — for university lawyers; the design assumes licence plus consent.
3. The Decree 2523/2017 text was not read in full: article numbers come from press reporting; seats per committee, voter conditions and family rules are configurable defaults. No later amendment was found.
4. Solidarity Fund: Decree 968/1982 is cited from one university page; faculty committee composition, income ceiling and amounts are unknown — assumed chaired by the VDE.
5. `medical_clinic` is in the governance catalog (lane VC, the Vice Dean for Community Service, as an editable default); the health-cover scheme is an organisation setting.
6. The Green Office template ships pre-ticked on the owner's word and the anti-violence template optional; the Dean heading the Green Office with the VDC as deputy follows Cairo University practice.
7. Crisis committee (Dean chair, VDC executive director), drill and training frequencies follow faculty guides, not a binding text.
8. Embassy attestation, the 25% extra time and the under-18 guardian rule follow sample bylaws and must match the university's.
9. Accreditation indicator numbers differ between issues; the evidence-pack mapping is editable.
10. Special-nature units (paid courses and consulting) are outside this chapter.

---

# PART C — Design System and UX Rules (binding for every screen)

Rules are numbered `UX-R…`, acceptance criteria `UX-AC…`. Every rule is `[DESIGN]` unless marked `[DEFAULT]` (seeded, editable by the organization admin); none is `[LAW]`. "SC" names a WCAG 2.2 success criterion. On an Arabic screen "start" is the right side, "end" the left.

### 1. Who we design for and the ten principles

Design for the least experienced user: a government employee (موظف) trained on paper ledgers, on a shared 1366×768 desktop, interrupted at the service window and afraid of irreversible mistakes. Deans and Vice Deans decide between meetings, often by phone; students use phones on weak connections.

1. **One screen, one job, one primary button.**
2. **One box, one destination.** Boxes sit side by side in a tidy grid.
3. **Same thing, same place.** Six templates with named slots; no free placement.
4. **Recognition over recall.** Navigation always shows icon plus Arabic label.
5. **Forgive, then protect.** Autosave and undo everywhere; confirmation only for irreversible acts.
6. **Show less, reveal on request** («خيارات إضافية»).
7. **Screen equals paper.** Words and field order of the official form; every final record prints.
8. **Stability beats novelty.** Labels, order and positions change only with an in-product notice.
9. **Creative but calm.** A metaphor is a skin over a standard component, never the only way in.
10. **Every state is designed:** empty, loading, error, no permission.

**UX-R1 Reuse first.** Where NextBrain already has a token (colour, font, radius, shadow, icon) or component (button, card, table, dialog, bookshelf, roadmap, statistics book), reuse it; values given here apply only where none exists. Structure and behaviour rules apply to every new screen; existing screens outside this feature are not restyled. Record each component named here as existing or new in `DISCOVERY.md`.

### 2. Information architecture

**UX-R2 Shell.** Every page shows, from start to end: organization identity, search box, notifications bell, help (؟), profile menu; beneath them a breadcrumb (مسار التنقل) of links. The host product's navigation gains one entry, «الكلية» `[DEFAULT: organization short name]`; nothing else moves.

**UX-R3 Three levels plus a record.**
- **Role home (الرئيسية)**, the landing page of the «الكلية» area (it replaces the host product's own home page only if `DISCOVERY.md` records that decision), with zones in fixed order: ① «أعمال لم تكتمل» (last three unfinished items); ② «مطلوب مني» (at most 7 rows, total count, «عرض الكل»); ③ «طلباتي»; ④ «وحداتي» (tiles); ⑤ «الإعلانات». Users belonging to no Unit (students, external applicants) see ①, ③ and a tile «طلب خدمة» opening the service catalog.
- **Organization hub (الكلية)**: Unit tiles in bands by supervisor, ordered `[DEFAULT]`: العميد؛ وكيل الكلية لشؤون التعليم والطلاب؛ وكيل الكلية لشؤون الدراسات العليا والبحوث؛ وكيل الكلية لشؤون خدمة المجتمع وتنمية البيئة؛ أمين الكلية؛ المجالس واللجان. Each band names its supervisor; the hub's search filters tiles.
- **Organization administration (إدارة الكلية)**: a page action on the organization hub, shown to organization admins, the founding admin, delegates holding an organization-wide bundle, the auditor and the DPO according to their permissions, opens a Hub of tiles for the screens that belong to no Unit: الهيكل التنظيمي، كتالوج الوحدات، المناصب، التفويضات، سجل الإجراءات، خريطة الاختناقات، حماية البيانات، إعدادات الكلية (organization settings, calendars, external bodies and the module-off fallbacks of Part D1.6), ما يحتاج تأكيد الكلية (the register of Part D1.8)، إعداد الكنترولات (the Controls setup wizard of B6, shown while a Control or the Examinations Unit is active).
- **Emergency tile**: when the `crisis_management` Unit is active, the tile «بلاغ طارئ» is pinned before zone ① of every role home; it is the only addition to the fixed zones.
- **Unit**: the unit rail plus the selected tab.
- **Record**: side panel or full page.

**UX-R4 One strip.** A page has at most one vertical strip, always on the start side (right), always listing the sections of what the user is in: the unit rail in a Unit, the step list in a Flow, the section list in a full-page Record. Where another chapter describes vertical tabs inside a unit tab, render the List template's views row instead.

**UX-R5 Unit rail (شريط التبويبات الجانبي).** Every Unit has exactly these eight fixed tabs, in this order and with these labels: ① Overview «نظرة عامة» ② Regulation & Guide «اللائحة والدليل» ③ Services «الخدمات» ④ Requests & Complaints inbox «الطلبات والشكاوى» ⑤ People served «المستفيدون» ⑥ Members & permissions «الأعضاء والصلاحيات» ⑦ Reports & statistics «التقارير والإحصاءات» ⑧ Settings «الإعدادات». After a divider come at most five unit-specific tabs from the Unit Template; a unit needing more places them as tiles inside one tab. Each item is icon plus label; the active item has a start-edge bar and bold text; only tab ④ carries a count badge. Tabs a user may not open are hidden, never disabled; a user with no role in the Unit sees tabs ①–③ only. The admin may hide a fixed tab that is empty for a Unit `[DEFAULT: none hidden, except «الخدمات» and «المستفيدون» on Units of kind council and committee]`; the order never changes.
Where a unit chapter describes a unit "home" (Finance Overview, Warehouses home, Control home, Research home and the like), that is the Unit's tab ① «نظرة عامة», built on the Hub template. The screens a unit chapter lists are reached from tiles on it or from at most five unit-specific tabs; a tile that would duplicate a fixed tab (التقارير، المستفيدون، الطلبات، الأعضاء، الإعدادات) is omitted. A home shared by several Units (the postgraduate "Sector home") is the Overview of the merged Unit or, when the Units are separate, their band on the organization hub.

**UX-R6 Record side panel (اللوحة الجانبية).** Clicking a list row opens the record in a panel entering from the end side (left); the list keeps its scroll position, filters and selection. The panel offers «فتح في صفحة كاملة» and «إغلاق»; Escape closes it. Flows, print previews, Person 360 and council sessions are full pages without the unit rail, with a back link.

**UX-R7 Global search.** One box, placeholder «بحث بالاسم أو الرقم القومي أو رقم الطلب أو اسم الخدمة». Results are grouped (الأشخاص، الطلبات، الخدمات، الوحدات), limited to what the user may see, and follow UX-R36.

**UX-R8 Notifications (الإشعارات).** The bell counts unread items needing the user's action. Its panel lists the latest seven and links to a List page grouped into «مطلوب مني» and «للعلم». Each notification opens exactly one record.

**UX-R9 Capacities without modes.** No "acting as" switch exists. A user with several capacities sees one merged «مطلوب مني» list; each row carries a capacity chip («بصفتك: رئيس القسم»، «بالتفويض عن عميد الكلية»). A record handled under a Delegation shows a persistent band (string 31) and its timeline entry names the Delegation. When several capacities permit a new action, the Flow's first step asks «الصفة», prefilled.

### 3. The only allowed screen templates

**UX-R10** Every screen is exactly one template; content goes only into its named slots. A need that fits no template is split into steps or logged as an open question.

| Template | Used for | Slots, in fixed position |
|---|---|---|
| **Hub** | role home, organization hub, Overview, Services, report index | title · description · search · view switch · bands of tiles · page action |
| **List** | requests, people, members, registers, a report | title with count · page action · search · views row · bulk bar · body · pagination |
| **Record** | a request, person, document, session | header (identifier, status chip, reference) · «المطلوب الآن» box · sections · action bar |
| **Flow** | any task longer than one short form | back link · step list · step title · hint · form · action bar · save indicator |
| **Reading** | Regulation & Guide, help, «ما الجديد» | title · contents list · text · last-updated stamp · one action |
| **Print** | official documents, printed lists | toolbar («طباعة»، «تنزيل ملف PDF») · A4 sheet |

**UX-R11 Action positions.** The page action (create, add) sits at the top, end side. The action bar of a Record or Flow sticks to the bottom, start-aligned, primary button first. It shows one primary button (the next expected step) and at most two others; further allowed actions open from one text button «إجراءات أخرى» (a one-level menu, UX-R52). Answer choices, such as a council outcome, are form options, not bar actions.

**UX-R12 List body variants.** Table (default); calendar grid for time-based data; matrix for two-dimensional assignment; stage board (at most five columns; items also move through a menu action). The view switch always offers the table.

**UX-R13 Record sections** come in fixed order: البيانات، المستندات، المسار، الملاحظات, then module sections. In the side panel they stack; a full-page Record with more than four sections lists them in the start-side strip.

**UX-R14 Overlays** (dialog, toast, people-picker, search results, notification panel) are not screens and never contain navigation.

### 4. Component and layout rules

**UX-R15 Grid and spacing.** `[DEFAULT if no token]` Spacing uses only 4, 8, 12, 16, 24, 32, 48, 64 px (16 inside and between tiles, 32 between sections). Content is at most 1280 px wide. Staff pages fit 1366×768 without horizontal scrolling.

**UX-R16 Tile (مربع).** Fixed anatomy: icon, title (at most two lines), one-line description, at most one number with its label, optional status chip. The whole tile is one link and contains no buttons. Tiles in a band share width and height: four per row from a 1100 px content area, three from 800, two from 520, otherwise one.

**UX-R17 The one table.** Column order: selection box, main identifier (the only link-styled cell), status chip, key date, owner, at most three more, row menu. Sticky header; 25 rows per page `[DEFAULT]`. The views row holds saved views (طرق العرض المحفوظة) and filter chips with «مسح التصفية». Selecting rows replaces it with the bulk bar: «المحدَّد: 3», at most three actions, «إلغاء التحديد»; «تحديد كل النتائج» is a separate action. Every table exports and prints. Below 768 px each row becomes a stacked card.

**UX-R18 The one form.** Single column, label above field, about 640 px wide. Every field is required unless its label ends with «(اختياري)»; no asterisks. A hint is one short sentence. Validate on leaving a field and on submit, never per keystroke. On error keep everything typed, show the message beside the field and repeat it in a top summary linking to each field. Never ask for data the system holds: prefill from Person 360 and show the source (SC 3.3.7). Autosave every change and show string 23. Dates are three boxes (day, month list, year) with an optional calendar. File upload states accepted types and size limit beforehand, accepts a phone-camera photo, shows progress and resumes after interruption.

**UX-R19 The one wizard (Flow).** Three to seven named steps, one topic each. The step list is vertical on the start side, each step with a status (لم يبدأ / قيد الاستكمال / مكتمل / لا يمكن البدء بعد); below 1024 px it collapses to «الخطوة 2 من 5». The back link «الخطوة السابقة» sits above the step title. The action bar holds «التالي» (or «التالي: {اسم الخطوة}») and the text button «حفظ واستكمال لاحقًا». The last step, «مراجعة البيانات», lists every answer with a «تعديل» link. A confirmation page then states the reference number, the next step and the expected time. Leaving at any point saves a draft. Every Flow prints a one-page «بطاقة الخطوات» generated from its step titles.

**UX-R20 Status chip (شارة الحالة).** Icon plus text, never colour alone (SC 1.4.1). Modules own the label; this table fixes the only categories and colours.

| Category | Colour | Request Engine states |
|---|---|---|
| Inactive | grey | draft, cancelled, expired |
| With the unit | blue | submitted, under_review, reopened |
| Waiting on the applicant | amber | returned_to_applicant, awaiting_payment |
| With another body | violet | referred, awaiting_council, with_external_body |
| Positive outcome | green | approved, completed |
| Negative outcome | red | rejected |

Overdue adds a red marker «متأخر» beside the chip.
Statuses of domain records defined in other chapters (SpendFile, Ticket, Registration, PGEnrollment and the like) use the same six categories: each chapter's seed data assigns every status to one category, an unassigned status renders as Inactive, and no seventh colour exists.

**UX-R21 Timeline (المسار).** Always vertical: oldest first for applicant tracking, newest first for audit logs (سجل الإجراءات). Each node: state icon, action in plain words, actor as Unit and Position, date and time. The current node is labelled «الخطوة الحالية»; future nodes are outlined with their expected duration.

**UX-R22 People-picker (اختيار الأشخاص).** One component everywhere: search by name, national ID or code; filter chips; rows with checkbox, photo, name, title and Unit; a tray «المختارون (3)» with removable chips; paste-a-list (one ID or code per line) reporting unmatched lines; a confirm button stating the count («إضافة 3 أشخاص»). Single selection omits the checkboxes.

**UX-R23 Empty, loading, error, no permission.** Empty: what belongs here, how it gets filled, one action. Loading: a skeleton of the layout plus «جارٍ التحميل…» after one second; never a blank page. Error: what happened, whether anything was lost, one recovery action; technical codes only inside a collapsed «تفاصيل للدعم الفني». On connection loss the form stays on screen and saving retries (string 20); "saved" is never shown before the save succeeded. No permission: string 21.

**UX-R24 Undo and confirmation.** Reversible actions run at once and show a toast with «تراجع» for at least ten seconds. A dialog appears only for final approval, granting or revoking a Delegation, issuing an official document, and archiving or retiring a record that has history (nothing with history is deleted). A short task form in an overlay, such as the referral dialog, falls under UX-R14 and is not a confirmation. Dialog buttons name the outcome; the destructive one is never preselected. When the action is itself a cancellation, the dismiss button is «رجوع», never «إلغاء».

**UX-R25 Charts.** At most one chart per screen, above its table; every value also appears as a number.

**UX-R26 Colour.** Without existing tokens `[DEFAULT]`: one calm deep-blue primary, neutral surfaces, the six chip colours, a focus colour; gold only as thin decoration. Offer dark mode only if the host product has one. Everything clickable looks clickable (border, fill or underline).

**UX-R27 Print layout.** `[DEFAULT]` A4 portrait (landscape for wide lists), 2 cm margins, black on white, Naskh text of at least 14 pt, no interface chrome. Slots: letterhead (university, faculty, Unit); reference number and date; centred title; body; signature blocks in configurable order (المختص، رئيس القسم / مدير الإدارة، يعتمد: عميد الكلية); blank stamp area; footer with serial, verification code and «صفحة 1 من 3». The system never draws or imitates the state-emblem seal (خاتم شعار الجمهورية). Lists repeat header rows and print totals.

### 5. Arabic and RTL rules

**UX-R28 Mirroring contract.** Define layout only as start/end, never left/right.

| Mirrors in RTL | Never mirrors |
|---|---|
| whole layout, text alignment, strip on the right, panel from the left | digits and numeric strings (national ID, phone, codes, amounts) |
| arrows, chevrons, breadcrumb separators ("back" points right) | clocks, calendar icons, check marks, search magnifier |
| linear progress (fills right to left), toggles, sliders, pagination | media controls and media progress |
| field icons; icons implying reading direction (list, send) | logos, photos, illustrations, e-mail addresses, URLs |
| the help icon (Arabic question mark ؟) | charts whose meaning would change |

**UX-R29 Mixed direction.** Isolate every user-entered or Latin fragment (course code, e-mail, request number) so neighbouring punctuation does not jump. Numeric columns align their units.

**UX-R30 Typography.** Reuse the product's Arabic font. Otherwise `[DEFAULT]` one Arabic sans family for the interface and one Naskh family for print. Body text at least 16 px (18 px in Reading), table text at least 14 px, line height 1.6–1.75. Never letter-space, italicise or justify Arabic; emphasise by weight. The profile menu offers «حجم الخط: عادي / كبير / أكبر».

**UX-R31 Digits.** `[DEFAULT]` Store Western digits (0–9). Show Western digits on screen and Arabic-Indic digits (٠–٩) on Arabic official prints; each is a separate organization setting. Every input accepts both sets and normalises silently. English documents use Western digits.

**UX-R32 Dates and time.** `[DEFAULT]` Gregorian calendar with Egyptian month names (يناير، فبراير، مارس، أبريل، مايو، يونيو، يوليو، أغسطس، سبتمبر، أكتوبر، نوفمبر، ديسمبر). Long form «15 ديسمبر 2026»; short form 15/12/2026 (day/month/year); 12-hour Cairo time with ص / م; week starts Saturday; academic year written 2026/2027; optional Hijri date on printed letters, off. Records always show the absolute date.

**UX-R33 Names.** One field «الاسم رباعيًا», hint «كما في بطاقة الرقم القومي»; never split it or validate it by counting words. Optional second field «الاسم بالإنجليزية (كما في جواز السفر)».

**UX-R34 National ID field (الرقم القومي).** `[DEFAULT]` Left-to-right, both digit sets, spaces and dashes ignored, live counter (n/14). The only blocking check is "exactly 14 digits". Assumed structure, used for warnings only: digit 1 century (2 = 1900–1999, 3 = 2000–2099); digits 2–7 birth date YYMMDD; digits 8–9 governorate-of-birth code (configurable list); digits 10–13 sequence, digit 13 odd = male, even = female; digit 14 check digit (algorithm unpublished, never validated). A number breaking the pattern shows string 17; derived values differing from recorded data show string 18; in both cases the user may continue. Derived birth date, governorate and sex appear read-only, labelled «مستخرج من الرقم القومي»; they prefill empty fields only, never overwriting recorded data. Non-Egyptians choose the identity type «جواز السفر»: free alphanumeric, left-to-right, plus nationality.

**UX-R35 Phone.** `[DEFAULT]` Mobile numbers have 11 digits starting 010, 011, 012 or 015 (configurable); accept +20 or 0020 and normalise; display left-to-right.

**UX-R36 Search normalisation.** Treat as equal: أ/إ/آ/ا; ة/ه; ى/ي; ؤ/ئ/ء (شؤون = شئون); text with or without diacritics and tatweel; «عبد الله» and «عبدالله».

**UX-R37 Plurals.** Every counted string has all six Arabic forms: لا توجد طلبات / طلب واحد / طلبان / 3 طلبات / 11 طلبًا / 100 طلب. Never join a number to a fixed noun.

### 6. Microcopy style guide

**UX-R38** Register: formal Egyptian administrative Arabic (فصحى إدارية مصرية). No dialect, English jargon, codes, exclamation marks or emoji; short sentences, main point first. Tanween fath is written before the alif throughout (أولًا، جدًّا، أيضًا، طالبًا): strings quoted in the chapters with «اً» (أولاً، جداً، أيضاً، تأديبياً، طبياً، مرشداً) are normalised to this form.

**UX-R39** Buttons are verbal nouns naming the outcome (حفظ، تقديم الطلب), never «نعم / لا» or «موافق».

**UX-R40** Gender-neutral: use «برجاء» plus a verbal noun, passive or impersonal statements, and suffix pronouns (طلبك، يمكنك). Never use imperative or second-person verbs (أدخل، تريد) or gendered adjectives about the user.

**UX-R41** An error says what is wrong and how to fix it, in the field's own words; never «خطأ غير معروف» or «بيانات غير صالحة»; never blame. A success message states the result and the next step.

**UX-R42** One term per concept, as in section 11 and the master glossary. «متابعة» means tracking a request and is never the "next" button. Domain action and status labels belong to their chapters; this table fixes generic strings.

| # | Context | Arabic string |
|---|---|---|
| 1 | Save | حفظ |
| 2 | Save draft | حفظ مسودة |
| 3 | Wizard next | التالي |
| 4 | Wizard back link | الخطوة السابقة |
| 5 | Resume later | حفظ واستكمال لاحقًا |
| 6 | Submit request | تقديم الطلب |
| 7 | Final approval | اعتماد |
| 8 | Reject | رفض الطلب |
| 9 | Refer | إحالة إلى… |
| 10 | Request missing documents | طلب استيفاء |
| 11 | Undo | تراجع |
| 12 | Cancel / go back | إلغاء — رجوع |
| 13 | Required field empty | برجاء إدخال الرقم القومي. |
| 14 | Wrong length | الرقم القومي يتكون من 14 رقمًا، والمكتوب 13 رقمًا. |
| 15 | Date order | يجب أن يكون تاريخ النهاية بعد تاريخ البداية. |
| 16 | Error summary title | برجاء تصحيح البيانات الآتية: |
| 17 | ID pattern warning | يبدو أن الرقم القومي غير مطابق للبطاقة. برجاء مراجعته. — الرقم صحيح كما في البطاقة |
| 18 | Derived-data warning | تاريخ الميلاد المسجَّل يختلف عن المستخرج من الرقم القومي. برجاء المراجعة. |
| 19 | File too large | حجم الملف أكبر من 5 ميجابايت. برجاء اختيار ملف أصغر. |
| 20 | Connection lost | انقطع الاتصال. لم تُحفظ آخر التعديلات بعد، وستُحفظ تلقائيًا عند عودة الاتصال. برجاء عدم إغلاق الصفحة. |
| 21 | No permission | ليست لديك صلاحية لعرض هذه الصفحة. للحصول عليها برجاء الرجوع إلى رئيس الوحدة. |
| 22 | Generic failure | تعذّر تنفيذ الإجراء، ولم تُفقد أي بيانات. برجاء إعادة المحاولة. |
| 23 | Autosave indicator | تم الحفظ الساعة 10:32 ص |
| 24 | Submitted | تم تقديم طلبك برقم {رقم الطلب}. يمكنك متابعته من «طلباتي». |
| 25 | Draft kept | تم حفظ الطلب مسودةً، ويمكن استكماله لاحقًا من «طلباتي». |
| 26 | Toast with undo | تم حذف المسودة. — تراجع |
| 27 | Confirm final approval | اعتماد القرار نهائيًا؟ لا يمكن التعديل بعد الاعتماد. — اعتماد نهائي / رجوع |
| 28 | Confirm revoking a Delegation | إلغاء التفويض الممنوح إلى {الاسم}؟ ستتوقف الصلاحيات المفوَّضة فورًا. — إلغاء التفويض / الإبقاء على التفويض |
| 29 | Session timeout | ستنتهي الجلسة خلال دقيقتين لعدم وجود نشاط. — تمديد الجلسة |
| 30 | Applicant action box | المطلوب منك الآن: رفع صورة بطاقة الرقم القومي |
| 31 | Delegation band | هذا الإجراء بالتفويض عن عميد الكلية — التفويض سارٍ حتى 31 ديسمبر 2026 |
| 32 | Trial-mode band | وضع التجربة — البيانات المعروضة غير حقيقية |
| 33 | Empty tasks | لا توجد أعمال مطلوبة منك الآن. |
| 34 | Empty regulation | لم تُكتب لائحة هذه الوحدة بعد. — كتابة اللائحة |
| 35 | No search results | لا توجد نتائج مطابقة. يمكن البحث بالرقم القومي أو برقم الطلب أو بجزء من الاسم. |

### 7. Metaphor catalog

**UX-R43** A metaphor is a visual skin over a standard component with identical data, actions and labels; clicking any part opens exactly what the fallback would. Reuse the existing bookshelf, roadmap and statistics-book components; never build a second version.

**UX-R44 Simple view.** Every metaphor screen has a view switch «عرض مصوَّر / عرض مبسّط». The profile menu holds a global «عرض مبسّط» preference that turns all metaphors off; it is on by default below 600 px `[DEFAULT]`.

**UX-R45** Whatever opens on hover (including the statistics book) also opens on keyboard focus and tap, stays while pointed at, and closes with Escape (SC 1.4.13).

**UX-R46** At most one metaphor per screen; never inside tables, forms or print; never on restricted data (health, disciplinary, legal, salary). Flat two-tone drawing with a text alternative.

**UX-R47 Admission test.** A new metaphor must become a row of this table, and only if it is an object employees already handle at work, maps one-to-one to the data, needs no legend, and has a plain fallback.
**Admitted signature ideas.** The product owner asked for the same creative-yet-clear thinking in every unit, so every visual idea named in section 2 of a Part A or Part B chapter is admitted to this catalog even when it has no row below — for example the advance hourglass (ساعة السلفة), the digital folder (ملف القيد الإلكتروني), the sealed envelope (المظروف المختوم), the scholar passport (جواز المبعوث), the activity passport (جواز الأنشطة), the green scoreboard tree (لوحة الكلية الخضراء) and the plan road (طريق الخطة). Each is built under four conditions: its data and labels come from its own chapter; its plain fallback is the standard component under the same Arabic title (timeline, table, chip or tiles), and «عرض مبسّط» switches to it; UX-R46 applies in full; and where a row below already covers the same idea, that row's drawing is reused rather than inventing a second one.

| Metaphor | Used for | Shows / interaction | Plain fallback | Do not use when |
|---|---|---|---|---|
| Parcel route (مسار الطلب) | any request, purchase or maintenance ticket | stations with dates, current station, expected time | vertical timeline | long audit logs |
| Building floors (مبنى الكلية) | organization hub | a floor per supervisor, a room per Unit with name plate and pending count | grouped tile grid | above 40 units; phones |
| Room door (باب القاعة) | halls and labs | door label (متاحة، مشغولة حتى 12:00، خارج الخدمة), capacity | row with status chip | comparing rooms |
| File folder (الملف الشامل) | Person 360 | cover with photo, name and code; a divider per section | Record with section list | comparing people |
| Key with tag (مفتاح التفويض) | Delegations | key = scope, tag = delegate and expiry, faded = ended | table with chips | editing detailed permissions |
| Round table (المائدة المستديرة) | council attendance | a seat per member with attendance state; quorum bar | attendance list | above 25 members; phones |
| Milestone road (طريق الرسالة) | postgraduate thesis path | milestones from registration to award, dates, current position | timeline | non-linear cases |
| Stage belt (سير الكنترول) | control pipeline | stages with the number of courses in each | summary row plus filter | per-student data |
| Shelves and bins (أرفف المخزن) | warehouse stock | a shelf per category, bin fill level, low-stock marker | stock table with level chips | ledgers, stocktaking |
| Budget jars (أبواب الموازنة) | budget chapters | fill by spent, committed, reserved and available (the Financial Affairs layers); figures always shown | stacked bar plus table | exact comparison |
| Bound booklet (كتيّب اللائحة) | Regulation & Guide | cover, contents, ribbon marks on the RegulationPage's fixed headings (e.g., «خدماتنا», «المطلوب منك») | Reading template | editing |
| Desk drawers (أدراج المكتب) | unit inbox summary | three drawers (جديد، قيد الإجراء، منتهٍ) with counts and oldest age | views row with counts | more than three stages |
| Approval stamp (ختم الاعتماد) | finally approved record, screen only | plain mark «معتمد» with position and date | chip plus approval line | print; any likeness to an official seal |
| Career ladder (السلم الوظيفي) | staff career history | a rung per grade or rank with dates; next eligible rung outlined | dated table | interrupted service |
| Year strip (شريط العام) | academic calendar, leave balance | twelve months with marked periods | dated list | exact day counts |
| Evidence shelf (رف الأدلة) | quality standards | a shelf per standard, a binder per indicator coloured by evidence status | checklist table with progress | reviewing a single item |
| Notice board (لوحة الإعلانات) | student activities, announcements | pinned cards with title, date and place | list | urgent alerts |
| Statistics book (كتاب الإحصاءات) | a Unit's tab ⑦ «التقارير والإحصاءات»; a course's or cohort's result | the existing statistics-book component: the cover carries the headline figure, each page one KPI from section 9 of the Unit's chapter with a one-line reading in words; opens on approach, focus or tap (UX-R45) | KPI tiles above the report table | comparing Units; print |

### 8. Accessibility, responsive and performance rules

**UX-R48** Conform to WCAG 2.2 level AA. Pages declare Arabic and RTL; Latin fragments are marked (SC 3.1.1, 3.1.2).

**UX-R49 Contrast.** Text 4.5:1; large text (from 24 px, or 19 px bold) 3:1; icons, input borders and focus indicators 3:1 (SC 1.4.3, 1.4.11).

**UX-R50 Targets.** Never below 24×24 CSS px (SC 2.5.8); buttons, rail items, checkboxes and row menus at least 44×44 px, 8 px apart.

**UX-R51 Keyboard.** Everything works by keyboard in visual RTL order; focus is always visible and never hidden behind sticky bars (SC 2.1.1, 2.4.7, 2.4.11); our standard ring is 2 px. Panels and dialogs trap focus and return it on close.

**UX-R52** Nothing needs dragging, double-click, right-click or hover; reordering always has «تحريك لأعلى / لأسفل» (SC 2.5.7). Menus have one level only.

**UX-R53** Errors are identified in text and announced; anything with legal or financial effect is reviewed before sending; toasts and autosave are announced as status; a session-timeout warning appears two minutes ahead and can be extended (SC 3.3.1, 3.3.4, 4.1.3, 2.2.1). Login allows paste and password managers (SC 3.3.8).

**UX-R54** Usable at 200% zoom and at 320 px width without two-direction scrolling (SC 1.4.4, 1.4.10).

**UX-R55 Motion.** No autoplay, carousels, moving text or parallax; transitions at most 300 ms; with reduced motion requested nothing animates.

**UX-R56 Screen readers.** Every icon button has an Arabic name; chips expose their text; tables associate headers. Test in Arabic on desktop and phone.

**UX-R57 Responsive.** From 1024 px the strip shows in full. Below it, a button «محتويات الوحدة» under the title opens the same list as a sheet and side panels become full-screen. Below 768 px everything is one column.

**UX-R58 Performance.** `[DEFAULT]` Every action is acknowledged within 0.1 s; anything slower than 1 s shows progress text; anything slower than 10 s continues in the background and notifies on completion. The layout does not shift after loading. On a slow mobile connection an applicant page shows useful content within 3 s.

### 9. Onboarding and help

**UX-R59** First sign-in shows one welcome page and, on the role home, a role checklist «خطواتك الأولى» (four to six tasks with progress); no forced tour.

**UX-R60** The help button (؟) opens the panel «المساعدة» with three to five answers for the current screen, each titled «كيفية …» with numbered steps; unit help links to that Unit's Regulation & Guide. The panel also offers «الإبلاغ عن مشكلة».

**UX-R61** A hint appears the first time a user reaches a feature; it is dismissible and stays available in «المساعدة».

**UX-R62 Trial mode (وضع التجربة).** `[DEFAULT: on]` From «المساعدة», staff may enter a demonstration Organization with sample data, the band of string 32 on every page, and a reset; nothing there touches real data.

**UX-R63** «ما الجديد» announces every change to a label, position or step order.

### 10. Acceptance checklist

- **UX-AC1** Every new screen is registered as one of the six templates; no element lies outside a named slot.
- **UX-AC2** No view has more than one primary button; every tile is a single link.
- **UX-AC3** Every Unit's rail shows the eight UX-R5 tabs (less any hidden under UX-R5) with their labels and order, then at most five unit-specific tabs.
- **UX-AC4** A user with no role in a Unit sees tabs ①–③ only; no tab is ever rendered disabled.
- **UX-AC5** Every strip renders on the right; no page has two.
- **UX-AC6** Any record is reachable from the role home in three clicks or one search.
- **UX-AC7** Shell items keep identical positions on every page; every breadcrumb segment is a link.
- **UX-AC8** A table row opens the side panel from the left; closing it restores scroll position, filters and selection.
- **UX-AC9** Back arrows point right; clocks, check marks, logos and digits are not mirrored.
- **UX-AC10** National IDs, phones, e-mails, URLs, codes and request numbers inside Arabic text render left-to-right with punctuation in place.
- **UX-AC11** Entering ٢٩٩٠١٠١١٧٠١٢٣٤ or 29901011701234 stores the same value and derives birth date 1 يناير 1999, governorate code 17, male.
- **UX-AC12** A 13-digit national ID blocks with string 14; a 14-digit one with an impossible date shows string 17 yet allows continuing.
- **UX-AC13** Derived national-ID data never overwrites recorded values; a difference shows string 18 without blocking.
- **UX-AC14** Screen and print digit settings switch independently; stored values stay unchanged.
- **UX-AC15** Every date shows day before month with Egyptian month names.
- **UX-AC16** Counted strings are correct for 0, 1, 2, 3, 11, 100 and 103.
- **UX-AC17** Searching «احمد عبدالله» finds «أحمد عبد الله»; searching «شئون» finds «شؤون».
- **UX-AC18** No Arabic text is letter-spaced, italic or justified; body text is at least 16 px, table text 14 px.
- **UX-AC19** No form shows an asterisk; optional fields end with «(اختياري)».
- **UX-AC20** A failed submission keeps all values and shows a top summary linking to each field, worded as the inline messages.
- **UX-AC21** Closing the browser mid-Flow and returning restores the draft at the same step.
- **UX-AC22** Every Flow ends with «مراجعة البيانات» and a confirmation page with a reference number, and prints its «بطاقة الخطوات».
- **UX-AC23** Reversible deletion shows a ten-second «تراجع» toast and no dialog; dialogs appear only in the four UX-R24 cases.
- **UX-AC24** Every status chip has icon and text; each Request Engine state shows its UX-R20 colour in every Unit.
- **UX-AC25** Selecting rows shows the bulk bar with the count; the people-picker reports unmatched pasted lines.
- **UX-AC26** Every list, tab and tile has empty, loading, error and no-permission states; a simulated connection loss never shows "saved".
- **UX-AC27** Official documents print on A4 without interface chrome, with every UX-R27 slot.
- **UX-AC28** An automated plus manual audit finds no WCAG 2.2 AA failure; no target is below 24×24 px.
- **UX-AC29** Every function completes by keyboard alone with visible focus; none needs drag, double-click, right-click or hover.
- **UX-AC30** With «عرض مبسّط» on, every metaphor screen shows its fallback with the same data, actions and labels; every metaphor is a row of section 7 or an admitted signature idea under UX-R47. With reduced motion requested, nothing animates.
- **UX-AC31** No staff page scrolls horizontally at 1366×768; every applicant Flow completes in one column at 360 px; nothing is lost at 200% zoom.
- **UX-AC32** A record reached through a Delegation shows string 31, and its timeline entry names the Delegation.
- **UX-AC33** No user-facing string contains an imperative or second-person verb, an exclamation mark or untranslated English.
- **UX-AC34** Help opens for the current screen; first sign-in shows «خطواتك الأولى»; trial mode shows its band and leaves real data unchanged.
- **UX-AC35** New screens use existing NextBrain tokens and components wherever `DISCOVERY.md` lists one.

### 11. UI glossary

| Arabic | Key | Meaning |
|---|---|---|
| الرئيسية | role_home | Personal landing page |
| مطلوب مني | my_actions | Items awaiting the user's action |
| أعمال لم تكتمل | unfinished_work | Drafts and interrupted tasks |
| الكلية | org_hub | Organization hub of Unit tiles |
| مربع | tile | Box leading to one destination |
| شريط التبويبات الجانبي | unit_rail | Fixed vertical tabs of a Unit |
| نظرة عامة | overview | Unit summary tab |
| اللائحة والدليل | regulation_guide | What the Unit does and requires |
| الخدمات | services | Service catalog tab |
| الطلبات والشكاوى | requests_inbox | Unit inbox |
| المستفيدون | people_served | People served, with history |
| الأعضاء والصلاحيات | members_permissions | Unit staff and permissions |
| التقارير والإحصاءات | reports | Reports and statistics tab |
| الإعدادات | settings | Unit settings |
| اللوحة الجانبية | side_panel | Record beside its list |
| الملف الشامل | person_360 | Person 360 profile |
| بطاقة الخطوات | steps_card | Printable steps of a Flow |
| المسار | tracking_timeline | Applicant-visible progress |
| عرض مبسّط | simple_view | Metaphors off |
| عرض مصوَّر | illustrated_view | Metaphor view |
| وضع التجربة | trial_mode | Demonstration data |
| المساعدة | help | Help for the current screen |

### 12. Assumptions to confirm

1. **Digits:** Western on screen, Arabic-Indic on official print.
2. **National ID structure** rests on secondary sources citing Interior Minister Decree 1121/1995 (executive regulation of Civil Status Law 143/1994); governorate codes and the check-digit algorithm are unconfirmed.
3. **Mobile prefixes** (010, 011, 012, 015) may change.
4. **Week start** Saturday, 12-hour clock, Hijri date off.
5. **Spelling** «شؤون» is this document's convention; Egyptian documents often write «شئون».
6. **Supervisor bands** follow the governance chapter's seed.
7. **Hiding a fixed tab** for councils, committees and controls: confirm which.
8. **Trial mode** needs an isolated demonstration Organization; confirm for version 1.
9. **Fonts, dark mode and icons** depend on what NextBrain ships.
10. **Labels** «المستفيدون», «مطلوب مني» and the rail labels should be tested with real employees before freezing.
11. **Arabic screen-reader pronunciation** of undiacritised labels needs testing.
12. **One word:** staff press «طلب استيفاء» and applicants read «مطلوب منك استيفاء»; «استكمال» is kept only for resuming a draft or a wizard step. Test the wording with real applicants.

---

# PART D — Integration: one system, not twelve modules

Parts A–C were researched, written and reviewed chapter by chapter. This Part makes them one system. Read it before Phase 1 and again before every phase.

## D1. Precedence and reconciliation rules

**D1.1 One owner per concept.** Every entity, request-type key, printable document and Person 360 section has exactly one owning chapter (registries in D2). Other chapters *reference* it. If you find a second definition while implementing, do not build it twice: use the owner's definition, add missing fields to the owner if truly needed, and log the case in `OPEN_QUESTIONS.md`. A flow listed in D2.4 binds both of its ends, including the few that only one chapter mentions.

**D1.2 Who wins when two chapters disagree.**
1. **A1 (Governance)** decides Organization, Unit, the Unit Template Catalog keys and Arabic unit names, Positions and their titles, Delegation, councils, Session, AgendaItem and CouncilDecision.
2. **A2 (Unified Request Engine)** decides RequestType and its extension points, the fourteen request statuses and their transitions, Referral, CouncilMemo, ClearanceLine, HandlerMatrix, WalletDocument, OfficialDocument, Hold, AuditLog, AccessLog, the three sensitivity levels, ConsentRecord, internal events, ProfileSection, RegulationPage, correspondence, LegalCase and the quality entities.
3. **Part C (UX)** decides screen templates, the eight fixed tabs and their Arabic labels, status-chip categories, metaphors and every generic Arabic string. A unit chapter's "Screens" section says *what* a screen contains; Part C says *how* it is laid out. Arabic strings quoted in unit chapters are examples of content: where one conflicts with Part C's microcopy rules or string table, Part C's form is implemented.
4. **Every other entity** is decided by the single chapter that defines it: StaffRecord, CareerDecision, LeaveRecord, PromotionCase — B1; BudgetLine, SpendFile, Advance, FeeSchedule, StudentCharge, FeeRelief, EntitlementSheet — B2; Item, StockMovement, Asset, CustodyRecord, ProcurementCase — B3; StudentFile, EnrollmentRecord, StatusDecision, DisciplinaryCase — B4; Bylaw, Term, CourseOffering, Section, TeachingAssignment, Registration, AdvisingAssignment, AcademicRecord, ResultSet, CustodyTransfer, ResultAmendment — B5; ExamSession, ControlScope, WorkAssignment, ResultBook, ApprovalRecord, RosterSnapshot, ExamTimetable — B6 (marks themselves stay in the existing Monitoring & Review service); PGEnrollment, Thesis, Publication, RewardClaim, MobilityCase, Loan — B7; Space, SpaceItem, Booking, Ticket, TimetableVersion and the teaching-quota table — B8; ActivityEvent, SolidarityApplication, HealthCard, Agreement, PartnerOrganization, EmergencyPlan, Incident, AccommodationProfile, ConfidentialCase — B9.
5. A unit chapter may tighten a core rule, or override a `[DEFAULT]` number for its own request types by saying so; it never adds a request status, a log, a hold mechanism, a document entity or a handler grid.
6. A `[LAW]` rule prevails over `[DEFAULT]` and `[DESIGN]` wherever it is written.
7. **Existing NextBrain models win over all of the above for *how* data is stored.** Timetable, courses, advisees, library, roadmap and Monitoring & Review already exist; chapters B5, B6 and B8 extend them. Where an entity named here overlaps an existing model (Course, Term, Section, timetable slot, advisee link, mark), the existing model is the owner and the fields of this spec are added to it.

**D1.3 Homonyms — do not confuse.** The sensitivity level `vault` is unrelated to the "results vault" (خزانة النتائج) and the "two-key vault" (خزينة الأرقام السرية). A finance "wallet" (محفظة, a funding source) is unrelated to the document wallet (حافظة المستندات, WalletDocument). The finance wallet kind `special_unit` means a self-financed centre (catalog template `special_nature_unit`), not the Unit kind `special_unit`. The Unit flag `restricted` (a visibility scope on a whole Unit) is not the sensitivity level `restricted` (on a field or record). «قائم بعمل» always means acting on a Position; the colleague who covers a person on leave is «البديل». "Decision" in A2 is A1's CouncilDecision. The existing course "library" of NextBrain (Part 0.3) is not the Library unit (المكتبة, B7). Chapters sometimes cite each other by working names ("the Governance chapter", "the Request Engine chapter", "the UX chapter", "the registration chapter"…): resolve them through the list in Part 0.7; rule and acceptance IDs (GOV-, REQ-, UX-, HR-, FIN-, PRW-, STU-, REG-, CTL-, PGR-, FAC-, SLC-) are the precise cross-reference form.

**D1.4 Statuses.** Every request in every unit uses only the fourteen A2 statuses. A unit that needs finer steps uses an A2 SubStatus label or its own domain record's state machine (a thesis, a spend file, an envelope, a booking, a maintenance ticket) linked to the request — never a new request status.

**D1.5 Unit resolution.** Unit template keys are exactly those of the A1 catalog. A service resolves to whichever active Unit hosts its template key (GOV-R14); units may be merged, renamed or re-parented without code changes. For a multi-instance template the owning instance is resolved by rule, never by asking the applicant to guess: `academic_department` → the applicant's department (or the department of the course or programme named in the form); `control` → the Control whose coverage includes the student's level, programme or department; `department_council` → the council of the resolved department; request types shared by `staff_affairs` and `faculty_affairs` → by applicant type (employees → `staff_affairs`; teaching and assistant staff → `faculty_affairs`).

**D1.6 Module-off behaviour (graceful degradation).** Any unit template may be switched off. For every cross-module dependency in D2.4 implement a provider interface with a neutral fallback, chosen per dependency in organization settings: (a) *skip* — the check passes and the timeline notes «الوحدة غير مفعّلة»; (b) *manual* — a handler of the requesting unit confirms the fact by hand with an attached proof; (c) *block* — the service is hidden until the provider unit is on. Default: (b) for money, custody, medical and legal facts; (a) for informational flows; (c) only where a chapter says the dependency is mandatory. Nothing may crash or dead-end because another unit is off.

**D1.7 Rule tags.** `[LAW]`, `[DEFAULT]`, `[DESIGN]` behave as defined in Part 0. Every `[LAW]` and `[DEFAULT]` value is a stored setting with: value, unit of measure, Arabic label, help text carrying the legal reference, `source_confidence` (`verified` | `needs_confirmation`), last editor and date.

**D1.8 "Needs confirmation" register (قائمة ما يحتاج إلى تأكيد الكلية).** Each chapter ends with "Assumptions to confirm with the faculty". Load every such assumption as a row in one screen under «إدارة الكلية»: the question in Arabic, the related setting(s), the current seeded value, and three actions — «تأكيد القيمة», «تعديل», «تأجيل». Settings marked `needs_confirmation` show a small amber badge wherever they are edited; printed forms never show an unconfirmed official form number. This turns every open research question into a two-minute decision for the faculty instead of a hidden guess.

**D1.9 Rulings taken while merging the chapters (binding).**
1. **Work distribution** is one entity, HandlerMatrix (A2), edited on one grid screen, «من يستقبل ماذا», in the fixed tab «الأعضاء والصلاحيات» (A1). «توزيع العمل» is reserved for a Control's WorkAssignment (B6).
2. **Three layers of absence cover, one trigger.** Position cover (A1: named deputy, statutory substitute, acting period), handler Substitute (A2: a member's request queue) and the leave substitute «البديل» (B1) are layers, not alternatives: an approved leave whose substitute accepted creates the A2 Substitute for the period when both are members of the same Unit, and marks the Position absent (activating its A1 cover) when the person holds one.
3. **Sensitive records versus the facts derived from them.** The detailed record — medical report, investigation file, sanction text, confidential case — follows REQ-R32 and is `vault` by default; social-research and income data are `restricted` (B9 §4) and reach the solidarity committee with the name hidden (SLC-R12). The administrative fact other units need — leave type and dates, "excuse medically supported", an active Hold, "arrangements: +25% time" — is `restricted` and is all that leaves the owning unit. A staff status statement therefore prints without sanctions by default; the variant listing unerased sanctions is issued only to an authority entitled to it.
4. **Pay data.** The entitlements desk of Financial Affairs keeps a minimal pay profile per person (basic salary, effective date, source reference), `restricted`, as the only home of salary figures; salary-based formulas and `pay_statement` read it. Nothing else stores pay.
5. **`fee_relief`** (instalment, deferral, exemption) is owned by Financial Affairs; its approval route is a `[DEFAULT]` to confirm. Solidarity decisions (`solidarity_aid`, Youth Welfare) enter it as system-opened requests.
6. **Postgraduate coursework** reuses the registration engine of B5 (a postgraduate Bylaw in B5's terms, beside B7's PGRuleProfile for the thesis clock; the main supervisor — the department head until one is appointed — approves in the advisor's place) and a postgraduate Control under the Vice Dean for Postgraduate Studies (B6). No second registration or marks system is built.
7. **Who teaches what** is keyed once, by the academic department (TeachingAssignment, B5); the timetable builder (B8) reads it and owns time, room, seat limit, the quota table and the excess-hours statement.
8. **Drag-and-drop** is always an optional shortcut beside an equivalent click or keyboard action (UX-R52); boards never exceed five columns — longer pipelines are grouped, or shown as a stage row with counts above a table.
9. **Creative metaphors are required, within rules.** The signature ideas in section 2 of every chapter are features to build, admitted to the Part C catalog under UX-R47, each with its plain fallback and the «عرض مبسّط» switch.
10. **Fixed tabs for special kinds.** Councils and committees hide «الخدمات» and «المستفيدون» by default; Controls keep all eight tabs. Screens that belong to no Unit live under «إدارة الكلية» (Part C).
11. **Student discipline** rules live only in B4 (STU-R21–R23); B6 states the exam-hall facts and points to them. Their legal values, like every value marked as an assumption, ship as settings flagged `needs_confirmation`.
12. **Accreditation standards** are importable data owned by A2; seed the editions named there and add the 2026 edition as a new StandardSet when its texts are published.
13. **Glossary.** The "master glossary" mentioned in Part C is the union of the glossaries in section 11 of every chapter: compile it into `docs/gov-org/GLOSSARY.md` and into the Arabic term base of the i18n layer, one Arabic term per concept.

**D1.10 IDs are stable.** Keep rule and acceptance-criteria IDs exactly as written; use them in test names and in `docs/gov-org/TRACEABILITY.md` (D6).

## D2. Registries

### D2.1 Module ownership map

|Key|Arabic name|Chapter|Specific modules beyond the standard skeleton|
|---|---|---|---|
|`faculty_council`|مجلس الكلية|A1|council machinery: inbox, agenda, quorum attendance, minutes, decision follow-up|
|`department_council`|مجلس القسم|A1; B5|council machinery; auto-created per department; inbox in department workspace|
|`education_students_committee`|لجنة شؤون التعليم والطلاب|A1; B4|council machinery; ESAC step of Student Affairs council paths|
|`postgraduate_research_committee`|لجنة الدراسات العليا والبحوث|A1; B7|council machinery; step of Path PG|
|`labs_devices_committee`|لجنة المختبرات والأجهزة العلمية|A1; B8|council machinery; yearly lab pack, shared-device calendar (FAC-R4)|
|`cultural_relations_committee`|لجنة العلاقات العلمية والثقافية الخارجية|A1; B7; B1|council machinery; step of Path CR and staff mobility requests|
|`libraries_committee`|لجنة المكتبات|A1; B7|council machinery; decides library purchase suggestions|
|`community_environment_committee`|لجنة خدمة المجتمع وتنمية البيئة|A1; B9|council machinery; referral target of `community_activity`|
|`timetable_committee`|لجنة الجداول الدراسية|A1; B8|council machinery; reviews TimetableVersion at `committee_review`|
|`student_disciplinary_board`|مجلس تأديب الطلاب|A1; B4|council machinery; DisciplinaryCase hearings as Sessions; restricted|
|`scientific_conference`|المؤتمر العلمي (للكلية / للقسم)|A1|council machinery only|
|`program_board`|مجلس إدارة البرنامج الخاص|A1|council machinery only|
|`qa_board`|مجلس إدارة وحدة ضمان الجودة|A1|council machinery only|
|`research_ethics_committee`|لجنة أخلاقيات البحث العلمي|A1; B7|council machinery; reviews EthicsApplication (`ethics_approval`)|
|`adhoc_committee`|لجنة مؤقتة|A1; B3|council machinery; end date, auto-archive; hosts procurement and stores committees|
|`academic_department`|قسم علمي|B5|offerings, teaching assignments and loads, course files, council inbox, department requests|
|`dean_office`|مكتب العميد|—|standard skeleton only|
|`vice_dean_office`|مكتب وكيل الكلية|—|standard skeleton only|
|`quality_assurance`|وحدة ضمان الجودة|A2|evidence shelf, standards, course-file tracker, surveys, audits, improvement board|
|`it_unit`|وحدة تكنولوجيا المعلومات|B5|accounts, results vault, read-only data browser, import/export, backups, support|
|`public_relations`|العلاقات العامة والإعلام|—|standard skeleton only|
|`legal_affairs`|الشؤون القانونية|A2|legal register of `vault` LegalCases: investigations, opinions, lawsuits; restricted|
|`decision_support`|وحدة دعم اتخاذ القرار|—|standard skeleton only|
|`student_affairs`|شؤون الطلاب (شؤون التعليم والطلاب)|B4|admission board, verification queue, student file, enrollment status, military, documents, discipline|
|`graduates_affairs`|شؤون الخريجين (الشهادات)|A1; B4|hosts `graduation_certificate`, `file_withdrawal` when on; else `student_affairs`|
|`youth_welfare`|رعاية الشباب|B9|events calendar, families, elections, activity passport, solidarity, budget|
|`student_union`|اتحاد الطلاب|B9|ElectionCycle, UnionMembership, activity committees; screens under the Youth Welfare home|
|`academic_advising`|وحدة الإرشاد الأكاديمي|B5|advisor selection and distribution, registration approval, risk board, specialization round|
|`examinations`|شؤون الامتحانات|B6|exam timetable, seating and seat numbers, rota, paper desk, e-exams, exam day|
|`control`|الكنترول|B6|war-room board, work grid, envelopes, secret numbers, mercy, result book, handoff|
|`spaces_labs`|خدمات المعامل والمدرجات والقاعات|B8|Space register, room cards, bookings, usage log, readiness checks, door QR|
|`planning_timetabling`|وحدة التخطيط والجداول الدراسية|B8|timetable builder, teaching loads, occupancy map, plans and KPIs, capacity study|
|`measurement_evaluation`|وحدة القياس والتقويم|A2; B6|exam-paper review (`exam_paper_review`), exam result analysis (`item_analysis`)|
|`elearning`|وحدة التعليم الإلكتروني|—|standard skeleton only|
|`field_training`|مكتب التدريب الميداني|B9|training cycles, placements, logbook, host evaluation, grade sheet|
|`student_support`|وحدة الدعم الطلابي|—|standard skeleton only|
|`disability_support`|وحدة دعم الطلاب ذوي الإعاقة|B9|`vault` AccommodationProfile, Accommodation Card editor; restricted|
|`international_students`|وحدة رعاية الطلاب الوافدين|A1; B4|hosts `residency_letter` when on; else `student_affairs`|
|`postgraduate_studies`|الدراسات العليا|B7|student files, thesis roadmap, rule profiles, deadline radar, examiners committees, supervision seats|
|`scientific_research`|البحوث العلمية|B7|research plan, publications, reward claims and schemes, ethics, projects, patents|
|`cultural_relations`|العلاقات الثقافية|B7|MobilityCase board, scholar reports, agreements, visiting professors|
|`library`|المكتبة|B7|loans desk, thesis deposits and shelf, automatic clearance|
|`journal`|المجلة العلمية|—|standard skeleton only|
|`innovation`|وحدة الابتكار وريادة الأعمال|—|standard skeleton only|
|`community_service`|خدمة المجتمع وتنمية البيئة|B9|community plan grid, agreements, PartnerOrganization registry, convoy sheets|
|`alumni`|وحدة متابعة الخريجين|B9|graduation-year shelves, AlumniProfile, career map, surveys, job board|
|`crisis_management`|وحدة إدارة الأزمات والكوارث|B9|emergency reports, incident board, risk matrix, plans, drills, broadcasts|
|`green_office`|المكتب الأخضر|B9|green scoreboard, monthly readings, initiatives, waste reports|
|`medical_clinic`|العيادة الطبية (الوحدة الطبية)|B9|Health Card, exam slots, clinic queue, referrals, medical opinions; restricted|
|`ohs`|وحدة السلامة والصحة المهنية|—|standard skeleton only|
|`special_nature_unit`|وحدة ذات طابع خاص (مثل مركز الاستشارات)|—|standard skeleton only|
|`training_unit`|وحدة التدريب والتوجيه الوظيفي|—|standard skeleton only|
|`anti_violence`|وحدة مناهضة العنف ضد المرأة (نقطة اتصال الكلية)|B9|`vault` ConfidentialCase intake, triage and referral; restricted|
|`council_secretariat`|أمانة المجالس|A1|standard skeleton plus the `council_clerk` role|
|`staff_affairs`|شؤون العاملين|B1|Staff Services for employees: leaves, attendance, performance reports, decision register, letters|
|`faculty_affairs`|شؤون أعضاء هيئة التدريس|B1|Staff Services for teaching and assistant staff: promotion workspace, long leaves, radar|
|`financial_affairs`|الشؤون المالية|B2|budget jars, disbursement journey, advances, entitlements, fees, wallets, reconciliation|
|`treasury`|الخزينة|A1; B2|hosts the collection desk (`fee_refund`, `fee_statement`, `fee_relief`) when on|
|`entitlements`|الاستحقاقات|A1; B2|hosts the entitlements desk (`entitlement_claim`, `entitlement_grievance`, `pay_statement`) when on|
|`procurement`|المشتريات (التوريدات)|B3|needs basket, annual plan, procurement cases, method advisor, suppliers|
|`warehouses`|المخازن|B3|receive/issue/return wizards, shelves, custody ledger, assets, stocktake, disposal|
|`maintenance`|الصيانة (الشؤون الفنية والهندسية)|B8|fault-ticket board, preventive plans, contracts and warranties|
|`secretariat_archive`|السكرتارية والأرشيف (الصادر والوارد)|A2|registers, circulations, letter composer, archive file plan; default intake unit|
|`admin_affairs`|الشؤون الإدارية|—|standard skeleton only|
|`security`|الأمن|—|standard skeleton only|
|`support_services`|الخدمات المعاونة|—|standard skeleton only|
|`custom_unit`|وحدة خدمية مخصصة|—|standard skeleton only|

### D2.2 Request-type registry

|Key|Arabic name|Owning unit template key|Chapter|
|---|---|---|---|
|`archive_copy`|طلب صورة طبق الأصل من مستند محفوظ|`secretariat_archive`|A2|
|`complaint_general`|شكوى|chosen Unit (default intake `secretariat_archive`)|A2|
|`course_file_approval`|اعتماد توصيف/تقرير مقرر|`quality_assurance`|A2|
|`data_access`|طلب الاطلاع على بياناتي|DPO (role `dpo`, no Unit)|A2|
|`data_correction`|طلب تصحيح بياناتي|Unit owning the profile section; DPO informed|A2|
|`evidence_request`|طلب استيفاء أدلة جودة|`quality_assurance`|A2|
|`exam_paper_review`|مراجعة الورقة الامتحانية|`measurement_evaluation`|A2|
|`grievance_decision`|تظلم من قرار|`secretariat_archive`|A2|
|`investigation_referral`|إحالة للتحقيق|`legal_affairs` (fallback `secretariat_archive`)|A2|
|`item_analysis`|طلب تحليل نتائج امتحان|`measurement_evaluation`|A2|
|`legal_opinion`|طلب رأي قانوني|`legal_affairs` (fallback `secretariat_archive`)|A2|
|`request_general`|طلب عام|chosen Unit (default intake `secretariat_archive`)|A2|
|`academic_promotion`|ترقية علمية|`faculty_affairs`|B1|
|`appointment_on_degree`|تعيين مدرس مساعد / مدرس|`faculty_affairs`|B1|
|`appraisal_grievance`|تظلم من تقرير الأداء|`staff_affairs`|B1|
|`assignment`|ندب|`staff_affairs`/`faculty_affairs`|B1|
|`clearance`|إخلاء طرف|`staff_affairs`/`faculty_affairs`|B1|
|`emeritus`|أستاذ متفرغ / طلب عدم الاستمرار|`faculty_affairs`|B1|
|`errand`|مأمورية|`staff_affairs`/`faculty_affairs`|B1|
|`experience_certificate`|شهادة خبرة|`staff_affairs`/`faculty_affairs`|B1|
|`financial_disclosure`|إقرار الذمة المالية|`staff_affairs`/`faculty_affairs`|B1|
|`grade_promotion`|ترقية وظيفية|`staff_affairs`|B1|
|`health_insurance`|التأمين الصحي|`staff_affairs`/`faculty_affairs`|B1|
|`higher_qualification`|حافز التميز العلمي|`staff_affairs`|B1|
|`leave_annual`|إجازة اعتيادية|`staff_affairs`/`faculty_affairs`|B1|
|`leave_casual`|إجازة عارضة|`staff_affairs`/`faculty_affairs`|B1|
|`leave_childcare`|إجازة رعاية طفل|`staff_affairs`/`faculty_affairs`|B1|
|`leave_exam`|إجازة أداء امتحان|`staff_affairs`/`faculty_affairs`|B1|
|`leave_hajj`|إجازة حج|`staff_affairs`/`faculty_affairs`|B1|
|`leave_maternity`|إجازة وضع|`staff_affairs`/`faculty_affairs`|B1|
|`leave_return`|إقرار عودة|`staff_affairs`/`faculty_affairs`|B1|
|`leave_sick`|إجازة مرضية|`staff_affairs`/`faculty_affairs`|B1|
|`leave_special`|إجازة خاصة|`faculty_affairs`|B1|
|`leave_spouse`|إجازة مرافقة الزوج|`staff_affairs`/`faculty_affairs`|B1|
|`leave_start`|إقرار قيام|`staff_affairs`/`faculty_affairs`|B1|
|`leave_unpaid`|إجازة بدون مرتب|`staff_affairs`/`faculty_affairs`|B1|
|`outside_work_permit`|ترخيص بعمل خارج الجامعة|`faculty_affairs`|B1|
|`permission`|إذن|`staff_affairs`/`faculty_affairs`|B1|
|`probation_confirmation`|تثبيت بعد فترة الاختبار|`staff_affairs`|B1|
|`resignation`|استقالة|`staff_affairs`/`faculty_affairs`|B1|
|`retirement`|إحالة للمعاش|`staff_affairs`/`faculty_affairs`|B1|
|`sabbatical`|تفرغ علمي|`faculty_affairs`|B1|
|`scientific_mission`|مهمة علمية|`faculty_affairs`|B1|
|`secondment`|إعارة / تجديد إعارة|`staff_affairs`/`faculty_affairs`|B1|
|`staff_data_update`|تحديث بيانات / إضافة مؤهل|`staff_affairs`/`faculty_affairs`|B1|
|`status_statement`|بيان حالة وظيفية|`staff_affairs`/`faculty_affairs`|B1|
|`study_leave`|إجازة دراسية / بعثة / منحة|`staff_affairs`/`faculty_affairs`|B1|
|`transfer`|نقل|`staff_affairs`/`faculty_affairs`|B1|
|`advance_settlement`|تسوية سلفة|`financial_affairs`|B2|
|`availability_statement`|إفادة بتوافر الاعتماد|`financial_affairs`|B2|
|`entitlement_claim`|طلب صرف مستحقات|`financial_affairs` (`entitlements` when on)|B2|
|`entitlement_grievance`|تظلم من استحقاق مالي|`financial_affairs` (`entitlements` when on)|B2|
|`fee_refund`|استرداد رسوم|`financial_affairs` (`treasury` when on)|B2|
|`fee_relief`|طلب تقسيط أو إعفاء من الرسوم / تنفيذ دعم التكافل|`financial_affairs` (`treasury` when on)|B2|
|`fee_statement`|إفادة سداد الرسوم|`financial_affairs` (`treasury` when on)|B2|
|`imprest_replenish`|استعاضة السلفة المستديمة|`financial_affairs`|B2|
|`line_reinforcement`|طلب تعزيز بند / مناقلة|`financial_affairs`|B2|
|`pay_statement`|بيان مفردات مرتب|`financial_affairs` (`entitlements` when on)|B2|
|`payee_inquiry`|استعلام عن مستحقات|`financial_affairs`|B2|
|`spend_request`|طلب صرف / شراء|`financial_affairs`|B2|
|`temp_advance`|طلب سلفة مؤقتة|`financial_affairs`|B2|
|`asset_correction`|طلب تصحيح بيانات أصل|`warehouses`|B3|
|`custody_statement`|بيان عهدة|`warehouses`|B3|
|`custody_transfer`|طلب نقل عهدة|`warehouses`|B3|
|`issue_request`|طلب صرف أصناف|`warehouses`|B3|
|`loss_damage_report`|بلاغ فقد أو تلف|`warehouses`|B3|
|`need_request`|طلب احتياج|`procurement`|B3|
|`return_request`|طلب ارتجاع أصناف|`warehouses`|B3|
|`scrapping_request`|طلب تكهين|`warehouses`|B3|
|`supplier_complaint`|تظلم مورد|`procurement`|B3|
|`urgent_purchase`|طلب شراء عاجل|`procurement`|B3|
|`enrollment_certificate`|إفادة قيد|`student_affairs`|B4|
|`enrollment_suspension`|وقف قيد|`student_affairs`|B4|
|`exam_excuse`|عذر عن امتحان|`student_affairs`|B4|
|`file_document_copy`|صورة مستند من الملف|`student_affairs`|B4|
|`file_withdrawal`|سحب ملف|`graduates_affairs` (else `student_affairs`)|B4|
|`form_endorsement`|اعتماد استمارة (مواصلات، تدريب)|`student_affairs`|B4|
|`graduation_certificate`|شهادة تخرج (مؤقتة / أصلية)|`graduates_affairs` (else `student_affairs`)|B4|
|`military_deferral`|تأجيل تجنيد|`student_affairs`|B4|
|`military_education_registration`|التربية العسكرية|`student_affairs`|B4|
|`new_student_enrollment`|قيد طالب مستجد|`student_affairs`|B4|
|`program_change`|تغيير التخصص / البرنامج|`student_affairs`|B4|
|`re_enrollment`|إعادة قيد|`student_affairs`|B4|
|`residency_letter`|خطاب إقامة|`international_students` (else `student_affairs`)|B4|
|`student_card`|كارنيه الطالب / بدل فاقد|`student_affairs`|B4|
|`student_clearance`|إخلاء طرف|`student_affairs`|B4|
|`student_data_correction`|تعديل بيانات|`student_affairs`|B4|
|`student_status_statement`|بيان حالة|`student_affairs`|B4|
|`transcript`|بيان درجات|`student_affairs`|B4|
|`transfer_in`|تحويل / نقل قيد إلى الكلية|`student_affairs`|B4|
|`transfer_out`|تحويل / نقل قيد من الكلية|`student_affairs`|B4|
|`account_support`|إنشاء أو استعادة حساب|`it_unit`|B5|
|`add_drop`|حذف وإضافة مقرر|`academic_advising`|B5|
|`advisor_change`|تغيير المرشد الأكاديمي|`academic_advising`|B5|
|`advisor_decision_appeal`|تظلم من قرار المرشد|`academic_advising`|B5|
|`course_equivalency`|معادلة مقررات|`academic_department`|B5|
|`course_withdrawal`|انسحاب من مقرر|`academic_advising`|B5|
|`data_export`|استخراج بيانات|`it_unit`|B5|
|`grade_improvement`|إعادة مقرر للتحسين|`academic_advising`|B5|
|`it_support`|دعم فني|`it_unit`|B5|
|`late_registration`|تسجيل متأخر|`academic_advising`|B5|
|`load_exception`|استثناء العبء الدراسي|`academic_advising`|B5|
|`open_section`|فتح شعبة أو زيادة سعة|`academic_department`|B5|
|`prereq_override`|استثناء متطلب سابق|`academic_department`|B5|
|`specialization_preferences`|رغبات التخصص (التشعيب)|`academic_advising`|B5|
|`teaching_assignment_change`|تعديل تكليف تدريسي|`academic_department`|B5|
|`technical_data_fix`|تصحيح فني للبيانات|`it_unit`|B5|
|`conflict_declaration`|إقرار الأقارب|`control`|B6|
|`invigilation_swap`|اعتذار أو تبديل ملاحظة|`examinations`|B6|
|`paper_complaint`|شكوى من الورقة الامتحانية|`examinations`|B6|
|`post_approval_correction`|طلب تصحيح خطأ مادي في نتيجة معتمدة|`control`|B6|
|`result_grievance`|التماس إعادة رصد الدرجات|`control`|B6|
|`special_committee`|طلب لجنة خاصة|`examinations`|B6|
|`timetable_clash`|شكوى تعارض في جدول الامتحانات|`examinations`|B6|
|`acquisition_suggestion`|اقتراح شراء كتاب|`library`|B7|
|`agreement`|اتفاقية تعاون|`cultural_relations`|B7|
|`conference_travel`|حضور مؤتمر|`cultural_relations`|B7|
|`defense_committee`|تشكيل / تجديد لجنة الحكم والمناقشة|`postgraduate_studies`|B7|
|`degree_award`|منح الدرجة|`postgraduate_studies`|B7|
|`ekb_account`|حساب بنك المعرفة|`library`|B7|
|`enrollment_extension`|مد القيد|`postgraduate_studies`|B7|
|`ethics_approval`|موافقة أخلاقيات البحث|`scientific_research` (review: `research_ethics_committee`)|B7|
|`library_clearance`|إخلاء طرف المكتبة|`library`|B7|
|`mobility_extension`|مد مهمة أو إجازة دراسية|`cultural_relations`|B7|
|`patent_record`|براءة اختراع|`scientific_research`|B7|
|`pg_admission`|طلب التقدم والقيد|`postgraduate_studies`|B7|
|`pg_certificate`|إفادة قيد / بيان درجات|`postgraduate_studies`|B7|
|`pg_enrollment_cancel`|إلغاء القيد|`postgraduate_studies`|B7|
|`pg_enrollment_suspension`|إيقاف القيد|`postgraduate_studies`|B7|
|`pg_exam_excuse`|عذر عن امتحان|`postgraduate_studies`|B7|
|`pg_letter`|خطاب تسهيل مهمة|`postgraduate_studies`|B7|
|`pg_re_enrollment`|إعادة القيد|`postgraduate_studies`|B7|
|`publication_reward`|مكافأة النشر العلمي|`scientific_research`|B7|
|`research_project`|تسجيل مشروع بحثي|`scientific_research`|B7|
|`return_report`|تقرير عودة|`cultural_relations`|B7|
|`scholar_report`|تقرير مبعوث|`cultural_relations`|B7|
|`similarity_check`|فحص الاقتباس|`postgraduate_studies`|B7|
|`supervision_change`|تشكيل / تعديل لجنة الإشراف|`postgraduate_studies`|B7|
|`supervision_statement`|بيان إشراف|`postgraduate_studies`|B7|
|`thesis_deposit`|إيداع رسالة|`library`|B7|
|`thesis_registration`|تسجيل موضوع الرسالة|`postgraduate_studies`|B7|
|`title_change`|تعديل عنوان الرسالة|`postgraduate_studies`|B7|
|`visiting_professor`|أستاذ زائر|`cultural_relations`|B7|
|`device_session`|حجز جهاز علمي مشترك|`spaces_labs`|B8|
|`equipment_need`|طلب احتياج أجهزة وتجهيزات|`spaces_labs`|B8|
|`external_repair`|طلب إصلاح خارجي|`maintenance`|B8|
|`fault_report`|بلاغ عطل|`maintenance`|B8|
|`keeper_handover`|تسليم وتسلم مكان|`spaces_labs`|B8|
|`makeup_lecture`|اعتذار ومحاضرة تعويضية|`planning_timetabling`|B8|
|`scrap_proposal`|اقتراح تكهين|`maintenance`|B8|
|`software_install`|طلب تثبيت برنامج بالمعمل|`spaces_labs`|B8|
|`space_booking`|حجز قاعة أو معمل|`spaces_labs`|B8|
|`spare_parts_issue`|طلب صرف قطع غيار|`maintenance`|B8|
|`teaching_availability`|تسجيل الأوقات المتاحة للتدريس|`planning_timetabling`|B8|
|`timetable_change`|طلب تعديل الجدول الدراسي|`planning_timetabling`|B8|
|`activity_approval`|طلب إقامة نشاط|`youth_welfare`|B9|
|`activity_record`|إفادة مشاركة في الأنشطة|`youth_welfare`|B9|
|`activity_signup`|الاشتراك في نشاط|`youth_welfare`|B9|
|`alumni_update`|تحديث بيانات خريج / بطاقة خريج|`alumni`|B9|
|`community_activity`|مقترح نشاط مجتمعي أو قافلة|`community_service`|B9|
|`confidential_report`|بلاغ أو طلب دعم سري|`anti_violence`|B9|
|`cooperation_agreement`|مقترح بروتوكول تعاون|`community_service`|B9|
|`election_objection`|طعن انتخابي|`youth_welfare`|B9|
|`emergency_report`|بلاغ طارئ|`crisis_management`|B9|
|`exam_accommodation`|طلب تيسيرات|`disability_support`|B9|
|`family_registration`|تسجيل أو تجديد أسرة طلابية|`youth_welfare`|B9|
|`green_initiative`|مبادرة خضراء|`green_office`|B9|
|`hazard_report`|ملاحظة سلامة|`crisis_management`|B9|
|`job_posting`|إعلان وظيفة أو تدريب|`alumni`|B9|
|`medical_referral`|تحويل طبي|`medical_clinic`|B9|
|`new_student_exam`|حجز الكشف الطبي للمستجدين|`medical_clinic`|B9|
|`solidarity_aid`|طلب دعم من صندوق التكافل|`youth_welfare`|B9|
|`solidarity_appeal`|تظلم من قرار التكافل|`youth_welfare`|B9|
|`training_appeal`|تظلم من تقييم التدريب|`field_training`|B9|
|`training_letter`|خطاب موجه لجهة التدريب|`field_training`|B9|
|`training_placement`|اعتماد جهة تدريب|`field_training`|B9|
|`trip_approval`|طلب تنظيم رحلة أو معسكر|`youth_welfare`|B9|
|`union_candidacy`|الترشح لانتخابات اتحاد الطلاب|`youth_welfare`|B9|
|`waste_report`|بلاغ هدر|`green_office`|B9|

Check: 179 keys (A2 12, B1 36, B2 13, B3 10, B4 20, B5 16, B6 7, B7 29, B8 12, B9 24); by script no key is defined in two chapters and every backticked key referenced in any chapter is defined — no exception; the only key-like token without a definition is `finance_clearance_step`, which 03_financial_affairs.md line 75 itself calls "not a request type" (four more table rows carry no key: 02 line 82, 03 line 77, 06 line 67, 10 line 70); B1 owners follow the applicant category (E → `staff_affairs`; A, F → `faculty_affairs`), and owners in A2, B3 and B6–B9 are read from each type's workflow because those chapters name no owner per type.

### D2.3 Shared entities and their owners

|Entity|Owning chapter|Used by|
|---|---|---|
|Organization|A1|all|
|Unit, Unit Template (catalog keys)|A1|all|
|Position, PositionAssignment, UnitMembership|A1|A2, B1–B4, B6 (ControlMembership extends them), B8, C|
|Delegation|A1|A2, B1–B8, C|
|CouncilProfile, CouncilMembership|A1|— (central)|
|Session, AgendaItem, AttendanceRecord, Minutes|A1|A2, B4, B5, B9, C|
|CouncilDecision|A1|A2, B4, B5, B7, B9|
|HandlerMatrix|A2 (§4.4; editor grid in A1)|A1|
|RequestType (FormField, RequiredDocument, EligibilityRule, WorkflowStep, SubStatus, SLAPolicy)|A2|B1–B9|
|Request, TimelineEvent, Appeal|A2|all|
|Referral|A2|A1, B1–B9|
|CouncilMemo, CouncilPath|A2|A1, B4, B5, B7|
|ClearanceLine|A2|B1–B5, B7–B9|
|FeeHook, BudgetHook|A2|B2, B6, B9|
|WalletDocument|A2|B1, B4 (FileDocument is its view)|
|OfficialDocument, OutputTemplate|A2|B1, B4; every chapter's printables|
|Hold|A2|B2, B4, B5, B6|
|Notification|A2|all|
|AuditLog, AccessLog|A2|A1, B1–B4, B9|
|Sensitivity level, ConsentRecord, DataSubjectRequest, BreachRecord, RetentionRule|A2|A1, B1, B4, B9|
|SecureLink|A2|B7, B9|
|ProfileSection (Person 360)|A2|A1, B1–B7, B9, C|
|RegulationPage|A2|every Unit, C|
|Correspondence, Circulation, ArchiveFile|A2|B1|
|LegalCase|A2|— (central; B1 reads sanctions)|
|StandardSet, Standard, Indicator, EvidenceItem, EvidenceRule|A2|B8, B9|
|CourseFile, Survey|A2|B5, B9|
|StaffRecord|B1|A1, B2, B5, B6, B8 (as rank, leave and retirement data)|
|CareerDecision|B1|B2|
|LeaveType, LeaveBalance, LeaveRecord|B1|B5, B6, B8|
|PromotionCase, PromotionRuleset|B1|A2; links B7 Publication|
|DeadlineItem|B1|— (central)|
|FundingSource (wallet), BudgetLine|B2|B7, B9|
|AuthorityLimit|B2|A1|
|SpendFile|B2|A2, B3, C|
|Advance|B2|A2, B9|
|EntitlementRule, EntitlementSheet|B2|B6, B7|
|FeeSchedule, StudentCharge, FeePayment, FeeRelief|B2|A2, B4, B7, B9|
|RevenueReceipt|B2|B3 (kept distinct from GoodsReceipt)|
|Item, StockMovement, Voucher|B3|— (central)|
|NeedRequest, NeedLine|B3|A2, B8|
|ProcurementCase, SupplyOrder, GoodsReceipt|B3|B2, B8|
|Asset|B3|B8|
|CustodyRecord, CustodyHandover|B3|B1, B8|
|Stocktake, LossDamageCase, DisposalCase|B3|B8|
|ApprovalMatrixRule|B3|A1|
|StudentFile, EnrollmentRecord|B4|B5|
|FileDocument, DocumentRequirement|B4|— (central)|
|StatusDecision|B4|B5 (dismissal proposals)|
|DisciplinaryCase|B4|B6; B9 gets yes/no only|
|NominationBatch, NominationRecord|B4|— (central)|
|Bylaw|B5|B6; B7 (credit-hour programmes, per B5 §8)|
|Term, CourseOffering, Section|B5|A2, B6, B8; B7 (per B5 §8)|
|TeachingAssignment|B5|B8|
|Registration|B5|B4, B7, C|
|AdvisorPool, AdvisingAssignment|B5|— (central)|
|StandingRecord, SpecializationRound|B5|B4|
|ResultSet, CustodyTransfer, ResultAmendment|B5|B6|
|AcademicRecord|B5|B4|
|ExamSession|B6|B5|
|ControlScope, ControlMembership (on A1's `control` Unit)|B6|A1, B5|
|WorkAssignment, Envelope, CustodyEvent, SecretNumberMap|B6|— (central)|
|CourseResultPipeline, ResultBook, ApprovalRecord|B6|B5|
|RosterSnapshot, RosterAmendment|B6|B5|
|StudentExamStatus, CheatingReport|B6|B4, B5|
|ExamTimetable, Hall, SeatingCommittee|B6|B8|
|Accommodation|B6|B9|
|ExamIncident|B6|B9 (kept distinct from Incident)|
|PGEnrollment, PGRuleProfile, Milestone|B7|C|
|Thesis, SupervisorAssignment, ExaminersCommittee|B7|B2|
|Publication|B7|B1|
|RewardScheme, RewardClaim|B7|A2, B2|
|MobilityCase, ScholarReport|B7|B1|
|Loan, ThesisDeposit|B7|— (central; feed the Library ClearanceLine)|
|Space, Building, ReadinessCheck|B8|B3, B6, C|
|SpaceItem|B8|B3|
|Booking, Ticket|B8|A2, C|
|TimetableVersion, Placement, TeachingActivity|B8|B5|
|TeachingLoad (quota table)|B8|B2, B5|
|Plan, Goal, Objective, Initiative, KPI|B8|— (central)|
|ActivityEvent, Participation, ElectionCycle, UnionMembership|B9|— (central)|
|ActivityBudget|B9|B2|
|SolidarityApplication|B9|A2, B2|
|HealthCard, MedicalOpinion|B9|B4, B6|
|PartnerOrganization, Agreement|B9|B7|
|AlumniProfile|B9|— (central; created from B4 graduation list)|
|TrainingPlacement|B9|A2, B6|
|EmergencyPlan, Drill, Incident|B9|B8; B6 (name kept distinct)|
|AccommodationProfile|B9|B6|
|ConfidentialCase|B9|A2|

### D2.4 Cross-module flows

|From → To|What flows|Trigger|Chapters|
|---|---|---|---|
|A1 governance → every module|Unit tree, lanes, heads, memberships, HandlerMatrix, Delegations, acting periods as the authorization source|assignment, absence or Delegation changes|A1 §8; A2 §8|
|Any Unit (A2 engine) ⇄ A1 councils|CouncilMemo becomes a `proposed` AgendaItem; back: item accepted or returned, CouncilDecision excerpt to the request timeline|Head approves the memo; minutes signed|A1 GOV-R37–R38; A2 REQ-R11–R12; B1, B4, B5, B7, B9 §8|
|A1 Unit switch-off → A2 engine|open requests and action referrals move to the successor Unit; its types leave the catalog|admin suspends or archives a Unit|A1 GOV-R15; A2 REQ-R10|
|A1 vacancy or absence → A2 engine|work goes to the deputy, acting head or Supervising Position|absence or vacancy recorded|A1 GOV-R6, GOV-R8; A2 REQ-R9|
|A1 → A2 Person 360|positions, memberships, delegations, council seats and attendance|each change|A1 §8; A2 §4.6|
|A1 Delegation ⇄ B2, B3|a Delegation alone never carries financial or contracting approval: AuthorityLimit and a delegable matrix rule are also needed|approval attempted by a delegate|A1 GOV-R19; B2 FIN-R7; B3 PRW-R6|
|A1 catalog → B6|Control Units created from `control`; the bound level, programme or department pre-fills ControlScope|controls setup wizard per ExamSession|A1 GOV-R24; B6 §4, §6|
|Owning modules → A2 engine and Person 360|EligibilityRules, ProfileSections, wallet kinds, OutputTemplates, Holds, module-created requests; every event to the timeline|module event|A2 §8; B1–B9 §4, §8|
|A2 engine ⇄ B2|FeeHook raises a StudentCharge, back `paid` or `exempt`; BudgetHook answered `available` or `unavailable` with reservation; refund flag opens `fee_refund`|submission, fee due, cancellation after payment|A2 §4.1, REQ-R21; B2 §8, FIN-R18|
|B2 → B4, B5, B6|`financial` Hold: blocks registration confirmation; result withheld at publication|charge unpaid; lifted by Financial Affairs|B2 FIN-R17; B4 §4; B5 REG-R27; B6 CTL-R28|
|B1 ⇄ A2 `secretariat_archive`|outgoing number for each external referral; returned decision registered as incoming|request reaches external step|B1 §8; A2 REQ-R13|
|B1 ⇄ A2 `legal_affairs`|`investigation_referral` out; sanction decision in|Dean assigns; authority decides|B1 §8; A2 §5, REQ-R29–R30|
|B1 ⇄ B2|unpaid leave, sick-pay tier, sanction deductions, increments out; `pay_statement` outputs in|CareerDecision recorded; statement requested|B1 §8; B2 §5, §8|
|B1 → B5, B6, B8|approved leave, secondment and retirement dates flag lectures and advisees, block placements, exclude from rota and exam committees; ranks for quotas|leave approved|B1 §8; B5 §8, REG-R20; B6 §8; B8 §8, FAC-R11|
|B1 ⇄ B7 `cultural_relations`|`scientific_mission`, `study_leave`, `sabbatical`, `secondment` pass `cultural_relations_committee`; approval creates MobilityCase; travel dates and return reports back|council approval|B1 §8, HR-R29; B7 §5, §8|
|B7 `postgraduate_studies` → B1|awarded degree opens `appointment_on_degree` and resolves the degree clock|degree awarded|B1 §8; B7 §8|
|B1 → B3 `warehouses`|retirement, transfer, long-leave and death events start the CustodyHandover|event decided|B1 §8; B3 §8, PRW-R27|
|B1 `clearance` → B2, B3, B5 `it_unit`, B7 `library`|ClearanceLines `cleared` or `has_dues`: finance, warehouses and library automatic, IT by manual tick|clearance step opens|B1 §4–§5; B2 §5; B3 PRW-R26; B5 §8; B7 §8; A2 REQ-R17|
|B4 `student_clearance` → B2, B7 `library`, B8 `spaces_labs`, B9 `youth_welfare`|ClearanceLines set automatically from dues, loans, open `device_session`, unsettled activity advance|clearance step opens|B4 §5; B2 §5; B7 §8; B8 §8; B9 §8|
|B2 ⇄ B3 `procurement`|`spend_request` linked to a ProcurementCase; commitment number; payment package; payment-order reference|case opened; commitment confirmed; Receipt posted|B2 §5, §8; B3 §8, PRW-R2|
|B4 ⇄ B2|enrolment and fee-assessment triggers out; fee status, `fees_due` holds, relief decisions in; fee-relief requests referred `for_action` to `fee_relief`|enrolment, payment, referral|B4 §5, §8; B2 §5, §8|
|B9 `youth_welfare` ⇄ B2|`solidarity_aid` decision opens `fee_relief`; activity advances and settlements; union-fee receipts split into the `special_fund` wallet read by ActivityBudget|decision approved; advance requested; fee paid|B2 §5, §8; B9 §8, SLC-R6|
|B6 → B2|committee and invigilation days for remuneration; `result_grievance` fee and refund|duty attended; grievance filed|B2 §8; B6 §5, §8|
|B8 `planning_timetabling` → B2|excess-hours statement (hours above quota)|timetable approved|B2 §8; B8 FAC-R3, §8|
|B7 ⇄ B2|fees from FeeSchedule; `publication_reward` payment as `entitlement_claim`; defence data for the arts. 293–295 sheet; conference advances; project budgets|claim approved; defence recorded|B2 §8, FIN-R13; B7 §8, PGR-R12, PGR-R25|
|B3 `warehouses` ⇄ B8 `spaces_labs`|Space is the only location list; Assets and CustodyRecords by location feed SpaceItem; condition and position back; `keeper_handover` creates a custody transfer|issue posted; keeper edit; handover|B3 §8; B8 §8, FAC-R8, FAC-R25|
|B8 `maintenance` ⇄ B3 `warehouses`|`spare_parts_issue` arrives as `issue_request`, `scrap_proposal` as `scrapping_request`; write-offs, transfers, stocktake results and warranty back; asset card opens `fault_report`|ticket needs parts; `cannot_repair`|B3 §5, §8; B8 §8, FAC-R23|
|B8 → B3 `procurement`|approved `equipment_need` creates `need_request`; order reference, vendor, cost, warranty terms back|council approval of the need|B3 §5; B8 §5, §8|
|B4 → B5, B6|enrolled lists per level and programme, seat-number base, excuse outcomes, deprivation decisions, cheating records|enrolment confirmed; Faculty Council decision|B4 §8; B5 §8; B6 §8, CTL-R6–R7|
|B5 → B4|standing, graduation candidates, dismissal proposals; AcademicRecord read-only for transcripts|results filed; term end|B4 §8; B5 §8, REG-R12, REG-R33|
|B4 ⇄ B5 `academic_advising`|Registration Officer (Student Affairs member) registers at the counter; advisor-opinion step added to `enrollment_suspension` and `program_change`|counter visit; request filed|B4 §8; B5 §5, REG-R26|
|B5 ⇄ B8 `planning_timetabling`|group sizes out; Section times, rooms, seat limits and quota table in; TeachingAssignment feeds TeachingActivity instructors|offering approved; timetable published|B5 REG-R5, REG-R13, §8; B8 §4, §8|
|B5 `it_unit` → B6|RosterSnapshot and later RosterAmendments|add/drop closes|B5 REG-R30; B6 §4, §8, CTL-R26|
|B6 `control` → B5 `it_unit`|approved ResultSet under a CustodyTransfer; received or refused; filed to AcademicRecord and published; corrections as ResultAmendment|council ApprovalRecord exists|B5 REG-R2, REG-R28–R29; B6 §8, CTL-R27|
|B5 `academic_department` → B6|exam committees, graders, component sheets, examiners' committee proposals|exam session planning|B5 §8; B6 §8, CTL-R2–R3|
|B5 → A2 `quality_assurance`|CourseFile specification and report through `course_file_approval`|coordinator submits|B5 §4, §8; A2 §5|
|B6 ⇄ A2 `measurement_evaluation`|paper checklist scores in; reconciled anonymised marks for `item_analysis` out|paper under review; course `council_approved`|B6 §3, §8; A2 §5|
|B6 `examinations` ⇄ B8 `spaces_labs`|rooms, exam capacities and lab devices in; exam blocks out, ranking above placements and bookings|exam timetable published|B6 §4, §8, CTL-R31; B8 §8, FAC-R18|
|B4 `exam_excuse` → B9 `medical_clinic` → B4 → B6, B5|MedicalOpinion `supported` or `not_supported`; accepted outcome only to Control; registration line `incomplete`|excuse filed; Faculty Council decision|B4 §5; B9 §4–§5, SLC-R20; B6 §5, CTL-R7; B5 REG-R10|
|B9 `disability_support` → B6 `examinations`|approved arrangements only (Accommodation), never the diagnosis|`exam_accommodation` approved|B6 §4, CTL-R36; B9 §5, SLC-R20|
|B6 `special_committee` → B9 `medical_clinic`|medical opinion on a temporary condition|request filed|B6 §5; B9 §4|
|B6 → B4 and A1 `student_disciplinary_board`|CheatingReport referral opens a DisciplinaryCase heard as a board Session; recorded decision read back by Control|report signed; Dean refers|B6 §4, §8, CTL-R9–R10; B4 STU-R22, §8; A1 GOV-R34|
|B9 `field_training` → B6|training grades as an imported component sheet|grade sheet sent to Control|B6 §8; B9 §6, SLC-R26|
|B7 ⇄ B5, B6|credit-hour postgraduate programmes reuse Bylaw, Term and Registration; rosters and results via RosterSnapshot and ResultSet; `pg_exam_excuse` outcomes to the postgraduate Control|registration; excuse decided|B5 §8; B6 §8; B7 §8|
|B9 `medical_clinic` → B4|`new_student_exam` fitness status only, feeding the enrolment readiness flag|exam result recorded|B4 §5, STU-R7; B9 §5, SLC-R17|
|B4 ⇄ B9 `youth_welfare`|enrolment status, study year, repeat flag, fee status, penalty yes/no out; solidarity outcomes in; fee-relief requests referred as `solidarity_aid`|candidacy or solidarity check|B4 §5, §8; B9 §8|
|B4 → B9 `alumni`|graduation list creates AlumniProfiles|graduation|B4 §8; B9 §8|
|B3, B4, B9 → A2 `legal_affairs`|legal opinion or referral: loss cases, supplier complaints, identity corrections, cooperation agreements|request step reached|B3 §5; B4 §5; B9 §5; A2 §5|
|B9 `community_service` ⇄ B7 `cultural_relations`|one Agreement entity (`kind` community or academic) and one PartnerOrganization registry|agreement drafted|B7 §4; B9 §4|
|B8, B9 → A2 `quality_assurance`|dated evidence by standard tag; unit statistics through EvidenceRules; SurveyCampaign as a Survey|evidence pack export|B8 FAC-R27, §8; B9 §2, §8; A2 §4.9, §8|
|B3 → A1 councils|procurement and stores committees are `adhoc_committee` Units; sessions and minutes in the Councils module|committee formed per case|B3 §3; A1 §5|
|B8 → A1 `timetable_committee`, `labs_devices_committee`|TimetableVersion review; yearly lab pack; `equipment_need` path|each term; yearly cycle|B8 §3, FAC-R1, FAC-R4; A1 §5|
|B9 → A1 councils|agreements and the community plan as agenda items; solidarity committee Sessions|item submitted; session held|B9 §4, §8; A1 §4|
|B9 `crisis_management` → C role home|tile «بلاغ طارئ» pinned on every role home|Unit active|B9 §6; C UX-R3|

One-sided: 11 flows are stated by one chapter only — 01_governance_setup.md l.200 (rank and seniority from `faculty_affairs` for council seats; 02 silent); 02_hr_staff_affairs.md l.42 (PromotionCase reads Publication; 08 silent); 08_postgraduate_research.md l.140 (Staff Affairs sends supervisors' secondments and long leaves; 02 silent) and l.85 (`acquisition_suggestion` to Procurement; 04 silent); 07_control_exams.md l.152 (duty counts to `faculty_affairs`; 02 silent); 04_procurement_warehouses.md l.128 (sale proceeds and custodian charges to Financial Affairs; 03 silent); 03_financial_affairs.md l.124 (Quality unit sends eligible tasks; 11 silent); 09_facilities_maintenance_planning.md l.63 and l.94 (`external_repair` and yearly maintenance needs to Procurement; 04 silent), l.61 (`software_install` to the IT Unit; 06 silent) and l.37 (Building reads EmergencyPlan and Drill; 10 silent); 10_student_life_community.md l.80–82, l.135 (`waste_report`, `hazard_report`, `emergency_report` to Maintenance and to Security, a skeleton-only template; 09 silent).

### D2.5 Person 360 sections

|Arabic section title|Contributed by|Person types|Sensitivity|
|---|---|---|---|
|الهوية وبيانات الاتصال|A2 core|all|not stated|
|الصفات والمناصب|A2 core; data from A1 (positions, memberships, council seats)|all with an affiliation|not stated|
|الطلبات والشكاوى|A2 core|all applicants|per request type|
|المراسلات|A2 core, `secretariat_archive`|all|not stated|
|حافظة المستندات|A2 core (WalletDocument)|all|per document|
|المستندات الصادرة|A2 core (OfficialDocument)|all|not stated|
|قرارات المجالس|A2 core; data from A1|persons concerned by a decision|not stated|
|التفويضات|A2 core; data from A1|delegators and delegates|not stated|
|الحجب|A2 core (Hold)|all|not stated; a disciplinary hold shows only «برجاء مراجعة {الوحدة}»|
|سجل الاطلاع|A2 core (AccessLog)|all|shown to the person|
|ملف الخدمة (StaffRecord)|B1, `staff_affairs`/`faculty_affairs`|employees, assistant staff, faculty|salary data `restricted`; medical reports and sanctions `vault`; rest not stated|
|مستحقاتي (financial tab)|B2, `financial_affairs`|staff payees; students (fee account)|salary data `restricted`, payroll rows visible per FIN-R26|
|no Arabic title: custody list and history, loss cases, clearance status|B3, `warehouses`|staff custodians|not stated|
|ملف الطالب (StudentFile): البيانات، الأوراق، القيد عبر السنوات، التجنيد، الرسوم الدراسية، المستندات الصادرة، الطلبات، التأديب|B4, `student_affairs`|undergraduate students|national-ID scans, enrollment status and Hold `restricted`; التأديب `vault`; rest not stated|
|السجل الأكاديمي (AcademicRecord, read-only)|B5, filed by `it_unit`|students|not stated|
|no Arabic title: custody, vault, reopen, approval and handoff actions (CTL-R37)|B6, `control`|not stated|not stated|
|no Arabic title: postgraduate file, theses supervised, publications, rewards, travel, loans|B7, its four units|postgraduate students; teaching and assistant staff|reward amounts and similarity reports limited to named roles|
|no Arabic title: AlumniProfile|B9, `alumni`|alumni|directory and map only with consent|
|البطاقة الصحية (HealthCard; not declared a section)|B9, `medical_clinic`|students|`restricted` status and emergency contact; `vault` optional fields|
|بطاقة التيسيرات (AccommodationProfile; not declared a section)|B9, `disability_support`|students|`vault` evidence; `restricted` arrangements|
|no Arabic title: ConfidentialCase and LegalCase|B9 `anti_violence`; A2 `legal_affairs`|persons named in a case|`vault`: absent from Person 360 outside the access list (REQ-R31)|

### D2.6 Rule and acceptance-criteria ID ranges

|Chapter|Rules|Acceptance criteria|Count check|
|---|---|---|---|
|A1|GOV-R1–R41|GOV-AC1–AC18|41 + 18, contiguous, unique|
|A2|REQ-R1–R37|REQ-AC1–AC15|37 + 15, contiguous, unique|
|B1|HR-R1–R41|HR-AC1–AC22|41 + 22, contiguous, unique|
|B2|FIN-R1–R26|FIN-AC1–AC16|26 + 16, contiguous, unique|
|B3|PRW-R1–R35|PRW-AC1–AC22|35 + 22, contiguous, unique|
|B4|STU-R1–R27|STU-AC1–AC12|27 + 12, contiguous, unique|
|B5|REG-R1–R34|REG-AC1–AC19|34 + 19, contiguous, unique|
|B6|CTL-R1–R37|CTL-AC1–AC18|37 + 18, contiguous, unique|
|B7|PGR-R1–R31|PGR-AC1–AC17|31 + 17, contiguous, unique|
|B8|FAC-R1–R27|FAC-AC1–AC15|27 + 15, contiguous, unique|
|B9|SLC-R1–R30|SLC-AC1–AC18|30 + 18, contiguous, unique|
|C|UX-R1–R63|UX-AC1–AC35|63 + 35, contiguous, unique|

Totals (by script): 429 rules and 227 acceptance criteria, 656 IDs; every range starts at 1 with no gap or duplicate, and every ID cited in another chapter resolves.

## D3. End-to-end journeys (cross-module acceptance scenarios)

Each journey must pass as an automated end-to-end test on the demo organization (D4) before the phase that completes it is closed. Steps are summaries: the exact behaviour of each step is defined by the chapter named in brackets, and the chapter wins on detail.

- **E2E-1 — A faculty in fifteen minutes.** The founding admin runs the Setup Wizard with defaults, un-ticks two pre-ticked units, adds one custom unit and two Controls, names the leadership and three unit heads [A1]. Result: the faculty building shows five lanes; every active unit opens with the fixed tabs of UX-R5 (councils and committees without the two that D1.9.10 hides) and a pre-filled Regulation & Guide [A2, C]; the "needs confirmation" register lists the seeded assumptions [D1.8].
- **E2E-2 — From nomination to first timetable.** Student Affairs imports the nomination file; a new student activates the account, completes the Admission Journey, uploads papers, books the medical examination (`new_student_exam`; only the fitness status of the Health Card reaches Student Affairs [B9]) and settles the fee assessment raised by Financial Affairs [B2]; an employee verifies the papers in the verification queue and receives originals at the desk; the Head confirms the enrollment batch once the four readiness flags are true (STU-R7) [B4]. On `enrolled`, the student gets an academic advisor automatically (REG-R17) [B5]; the system proposes a term plan, the student confirms, the advisor approves, and the student sees the timetable with rooms [B5, B8].
- **E2E-3 — A request that travels to a council and comes back.** A student applies for enrollment suspension; Student Affairs reviews, asks for one more document, obtains the advisor's opinion (the step B5 inserts), the Vice Dean endorses, then the Unit Head approves an auto-drafted memo to the Education and Student Affairs Committee and, when its recommendation returns, the pre-drafted memo to the Faculty Council (CouncilPath); in each body the chair approves the agenda, the session reaches quorum, the decision is recorded and the minutes signed [B4, B5, A2, A1]. Result: the decision excerpt returns to the request, the handler executes it in one click, the student sees every station on the tracking line with "عند مَن الآن؟" correct at each step, and the EnrollmentRecord becomes `suspended` through an effective StatusDecision (STU-R24).
- **E2E-4 — Leave with a substitute.** A teaching assistant (معيد) requests annual leave (`leave_annual`; faculty members have no annual-leave balance, HR-R15); the nominated colleague accepts the substitute handshake; the department head approves, the unit checks and the Dean or his delegate decides [B1, A2]. Result: leave balance updates; the absence flags the affected sessions in the timetable, is a hard conflict for new placements (FAC-R11) and removes the person from Control presence days and invigilation rotas on those dates [B8, B6]; the accepted substitute becomes the applicant's A2 Substitute where both are members of one Unit (D1.9.2); repeated for an employee who heads a Unit, the Position is marked absent and the deputy acts during the period [A1].
- **E2E-5 — Promotion file to the university and back.** A lecturer opens the promotion-readiness meter, applies; the file passes the department council, goes to the SCU permanent scientific committee as an external referral with an outgoing number, the committee's report is recorded on return, the file passes the department council again and the faculty council, then leaves for the university council as a second external referral; the decision is recorded months later with its number, date and scan (HR-R37) [B1, A1, A2]. Result: the Career Road gains a milestone and council seat-rotation data updates.
- **E2E-6 — From a need to an asset on a desk.** A lab supervisor (the lab's Space Keeper) raises a `need_request`; the Unit Head approves; stores confirms "not in stock"; the procurement case opens a `spend_request`, the availability light reserves the amount and Financial Affairs returns the commitment number (PRW-R2); the method advisor proposes the lawful method and approver; after supply, the inspection-and-receipt record and addition voucher are issued, the device becomes an Asset with a QR identity card, is issued to the supervisor's custody and placed in the lab; the payment package goes to Financial Affairs [B3, B2, B8].
- **E2E-7 — A fault reported in ten seconds.** A student scans a door QR and reports a broken projector as a guest; a second person taps "me too"; Maintenance confirms a blocking fault, the room leaves the timetable with relocation suggestions, a spare part is issued from the warehouse, the ticket becomes `fixed`, the room returns, and the ticket closes on the reporter's confirmation or after three days (FAC-R22) [B8, B3, A2].
- **E2E-8 — An exam season.** Examinations builds the exam timetable, halls and seat numbers and a fair invigilation rota; Control receives sealed envelopes, assigns secret numbers, marks are entered and reviewed in the existing Monitoring & Review service under the "who reviews what" grid, identities return through the two-key vault once the sheets are locked (CTL-R18), the mercy simulator is applied under a rule set that carries its council decision reference, the book is signed, the examiners' committee minutes it, the Faculty Council approves the result, and the ResultSet is handed to the IT Unit under a two-party record, filed and published by IT; a student files a result grievance, two other members re-tally, and after the Faculty Council's decision Control issues a ResultAmendment through a new hand-over [B6, B5, B8, A1].
- **E2E-9 — A medical excuse without a diagnosis leaving the clinic.** A student submits `exam_excuse` with a report; the report is a `vault` field read only by the clinic, which records only the outcome (`supported` or `not_supported`); the Education and Student Affairs Committee recommends and the Faculty Council decides; Control receives the outcome flag and nothing else [B4, B9, B6, A2 sensitivity].
- **E2E-10 — A thesis from registration to award.** A postgraduate student follows the Thesis Journey: registration, supervision, annual reports, an extension memo generated before the legal clock expires, readiness checklist, examiners committee, defense and award through the council path [B7, A1]. If the student is an assistant-staff member, Staff Affairs receives the "degree awarded" event [B1].
- **E2E-11 — A publication reward.** A staff member uses the reward calculator, submits the claim with proofs, the research officer verifies, the Vice Dean approves, the system opens the payment request (`entitlement_claim`), Financial Affairs runs the availability check and marks it paid; the money trail is visible to the applicant [B7, B2].
- **E2E-12 — Clearance for a retiring employee.** One clearance request fans out in parallel to the listed units; the warehouse line clears automatically when custody is zero and blocks while an item is open; the library and finance lines answer; the final clearance document carries a QR [B1, B3, B7, B2, A2].
- **E2E-13 — A confidential report.** A person files an anonymous report to a protected-support unit and follows it with the follow-up code; the record is `vault`; an organization admin cannot see it and is offered no break-glass on it (SLC-R23). In the same journey the Dean uses break-glass on a student's clinic record, a kind where B9 allows it: the access needs a typed reason, lasts 24 hours, is notified to the unit head, the DPO and the student, and appears under "من اطّلع على ملفي" [B9, A2].
- **E2E-14 — Delegation and absence.** The Dean delegates management of one unit until a date and is later marked absent; the delegate and the acting Vice Dean each see only what their authority covers, every action is stamped with whose authority was used, and access ends by itself on expiry [A1].
- **E2E-15 — Evidence that collects itself.** A course coordinator completes the course specification and report; Quality pins a completed request and a signed council minute as evidence; the evidence shelf shows which indicators are still missing [A2].
- **E2E-16 — The Dean's morning.** The Dean opens the role home (UX-R3): «مطلوب مني» lists what awaits him — approvals, decisions to follow up, overdue notifications of council minutes (GOV-R32) — each row opening one record. The organization hub shows every Unit with its pending count; from «إدارة الكلية» he opens the bottleneck map, Positions (vacant heads highlighted) and Delegations (those expiring within seven days); from Financial Affairs, the Dean's money page and the budget jars; during exams, a Control's war-room board. Every number opens its list, and no screen outside the Part C templates is added [A1, A2, B2, B6, C].

## D4. Seed data and the demo organization

- **Seed data (ships with the product, per organization, editable):** the Unit Template Catalog with each template's bundle; all request types of Parts A–B as `published` templates; rule profiles and settings with their legal references; standard sets for quality; the external-bodies list; wallet document kinds; output templates for every printable document; notification templates; the working week (Sunday–Thursday), time zone `Africa/Cairo`, academic-year pattern and Egyptian official holidays as editable calendars.
- **Demo organization (for trial mode, tests and E2E journeys):** a fictional "كلية الحاسبات والمعلومات — جامعة النموذج" with three academic departments, the default units, two Controls, about 40 staff across ranks, 15 employees, 300 students across four levels, 10 postgraduate students, 12 rooms with assets, one term's courses and timetable, a budget across the six chapters, and requests in every status. All people, national IDs and phone numbers must be obviously fictional and never collide with valid real identifiers. Demo data lives in a separate organization and can be wiped with one command.

## D5. Cross-cutting engineering requirements

1. **Authorization** is enforced server-side on every read and write, resolved in this order: Position → Delegation / acting period → unit role → HandlerMatrix ticks → sensitivity level. The UI hides what the server would refuse; it never replaces the server check. Add automated tests that call each new endpoint as an unauthorized persona.
2. **Tenancy.** Every new record carries the organization; cross-organization access is impossible by construction. Keep `parent_organization_id` so a University can contain faculties later; do not build university features now.
3. **Time and calendar.** Store instants in UTC, display in `Africa/Cairo`; SLA arithmetic uses the working-day calendar; academic years and terms are first-class and every academic record is tied to one.
4. **Files.** Reuse the existing storage. Versioned, never overwritten; type and size limits configurable; images accepted from a phone camera; every download of `restricted`/`vault` files is logged.
5. **Printing.** Every printable document renders in Arabic RTL with the faculty letterhead, serial, QR, and the digits convention from settings; reprints raise the copy counter.
6. **Import/export.** Every bulk import uses a downloadable Arabic Excel template with a column-mapping step, a dry-run report (rows accepted / rejected with reasons) and an undo for the last import, offered while no later record depends on the imported rows. Every table exports to Excel.
7. **Concurrency and integrity.** Decisions, hand-overs and counters use optimistic locking or transactions so two people cannot decide the same item or issue the same serial; all event handlers are idempotent.
8. **Performance.** Lists paginate and search on the server; a unit inbox with 50,000 requests and a people list with 20,000 persons stay within the limits of UX-R58; the role home loads its counters asynchronously.
9. **Observability.** Structured logs for every state transition; failed notifications and failed event handlers are visible to the IT unit with a retry action.
10. **No data loss.** Nothing with history is deleted — units, people, request types and documents are archived or retired. Destruction exists only where a chapter defines a formal procedure.
11. **Privacy.** Field-level sensitivity from A2 applies to APIs, exports, search indexes, notifications and logs alike (for a `vault` record the AuditLog stores a reference and the names of the changed fields, never the content). National IDs are masked in lists by default.
12. **Localization.** All strings in the i18n layer; Arabic complete; no hard-coded text in components; plural forms and gender-neutral wording as in Part C.

## D6. Traceability

Maintain `docs/gov-org/TRACEABILITY.md`: one row per rule ID and acceptance-criteria ID in this document → where it is implemented (file/module) → the automated test that proves it → status. A phase is not done while any of its IDs has neither an automated test nor, where automation is impossible, a dated manual check (E3.3). Journeys E2E-1…16 are rows too.

---

# PART E — Delivery plan, Definition of Done and test strategy

## E1. How to run this project across many sessions
This specification is larger than one working session. Work so that any session — including a brand-new one with no memory — can continue safely.

- **Session start protocol.** Read `docs/gov-org/PROGRESS.md`, then Part 0, Part D1 and the Parts listed for the current phase (table below). Then read `DISCOVERY.md` (stack, baseline and concept mapping) and `OPEN_QUESTIONS.md`, check the repository (branch, last commits, uncommitted changes) and run the test suite. If the working tree does not match `PROGRESS.md`, finish or revert the interrupted step first and record which you did. Do not re-read the whole document every session.
- **`PROGRESS.md` is the source of truth for state**: current phase and step, what is done, decisions taken (with reasons), deviations from this spec (with reasons), open questions, the stubs in place (E2), the hash of the last commit that closed a step, and the exact next action. Update it before ending any session and after every completed step.
- **Checkpoints.** At the end of each phase write a short phase report in `PROGRESS.md` (what shipped, tests added, acceptance IDs covered, known limitations). Continue to the next phase automatically unless there is a blocking conflict as defined in Part 0. Never skip ahead to a later phase to "save time".
- **Small, reversible steps.** One coherent change per commit; migrations reversible; the feature flag stays off by default in every real environment for the whole project and is switched on only for the demo organization and for test runs; a unit template whose phase has not closed is not offered in the catalog of a real organization.
- **No silent scope cuts.** If something cannot be built as specified, record it under "deviations" with the reason and the closest behaviour you implemented.

## E2. Phases

Each phase lists what to read, what to build and what must be true to close it. "All ACs" means every acceptance criterion of the named chapter passes as an automated test.

| Phase | Read | Build | Close when |
|---|---|---|---|
| **0. Discovery** | Part 0; A1 §4; A2 §4; B5 §8 and B6 §8 (the inspect-first and Monitoring & Review contracts); C §§1–4; D1; E | `DISCOVERY.md`, concept mapping, adapted plan | Checkpoint 0 of Part 0 |
| **1. Foundation: structure** | A1 (all of it; sessions, agenda, decisions and Delegations are built in Phase 3), C, D1, D4 | Feature flag; Organization; Unit tree and kinds; Unit Template Catalog and the bundle loader for names, kinds, lanes, head titles and roles (request types, services and Regulation & Guide text load in Phase 2, each unit module's own bundle in its phase); Setup Wizard; Positions and assignments; memberships; council and committee Units with their CouncilProfile and ex-officio CouncilMembership seats (sessions, agenda and seat rotation wait for Phase 3); the work-distribution grid «من يستقبل ماذا» (HandlerMatrix; its rows are the Unit's request types from Phase 2 on); permission resolution; shared AuditLog; the shell, role home, organization hub and «إدارة الكلية» hub (UX-R2, UX-R3), global search, notifications panel and help panel (UX-R7, UX-R8, UX-R60); the unit shell with the fixed tabs, a tab whose content belongs to a later phase showing its designed empty state; the design-system building blocks of Part C mapped onto existing components; "needs confirmation" register (each later phase loads its chapter's section 12 rows into it) | GOV-AC1–AC4, AC18; every UX-AC that applies to the screens built so far (the same holds in every later phase; the full set UX-AC1–AC35 is audited in Phase 13); E2E-1 as far as the faculty building and the unit shell |
| **2. Foundation: request engine** | A2 §§1–3, 4.1–4.6, 5–8, 10 (engine), C, D1 | Request types and builder; loading of the request types, services and Regulation & Guide text of every template bundle shipped so far; request lifecycle with all transitions; apply wizard; My requests; unit inbox and request workspace; referrals for action / opinion / information; SLA with pauses; holds; wallet; official documents and the public QR verification page; notifications; People served; Regulation & Guide; Person 360 core sections; sensitivity levels, AccessLog, consent, anonymous and guest intake, secure links; generic complaint and grievance types | REQ-AC1–AC4, AC6, AC7, AC9–AC15 (the automatic custody line of AC12 uses a test provider until Phase 9); GOV-AC5, AC6, AC11; E2E-1 complete |
| **3. Delegation, absence and councils** | A1 (delegation, councils), A2 (council memo, external referral, correspondence) | Delegations and acting periods; councils, memberships, sessions, agenda, attendance and quorum, decisions, minutes, follow-up; council memo hand-off and decision write-back; external-body referrals; correspondence registers, circulation and archive | GOV-AC7–AC10, AC12–AC17; REQ-AC5, AC8; E2E-3 (with a temporary demo request type; re-run with the real `enrollment_suspension` in Phase 5), E2E-14. Rank and seniority for GOV-AC14 and AC17 come from the existing instructor data or a manual field until Phase 8 |
| **4. Student Affairs** | B4 | Admission import and journey, digital folder, verification queue, desk, enrollment statuses and rollover, student services and documents, military follow-up, discipline records | All STU ACs |
| **5. Academic departments, registration, advising, IT custody** | B5; existing timetable/courses/advisees code | Department workspace; bylaw rule profile; course offering and demand; registration with the two doors and advisor approval; advisor selection and automatic distribution; IT data-custody records | All REG ACs except REG-AC12, AC13, AC15 (closed in Phase 7) and REG-AC16 (Phase 6); E2E-3 with the real request type; E2E-2 with medical fitness and fee settlement confirmed through the manual fallback of D1.6 and rooms read from the existing timetable |
| **6. Spaces, maintenance, planning and timetabling** | B8 | Space register and room cards (until Phase 9 Space contents come from a provider backed by a read-only imported list of tag, name, serial, Space and custodian; exam blocks, approved leave and the EmergencyPlan file arrive through providers with test doubles until Phases 7, 8 and 11); My Spaces; booking; QR fault reporting and maintenance; assisted timetabling with time profiles; teaching-load table; strategic plan road | All FAC ACs; REG-AC16; E2E-7 (warehouse step stubbed until Phase 9) |
| **7. Controls and examinations** | B6; existing Monitoring & Review code (deep-dive from Phase 0) | Controls and coverage map; work grid and review scope enforced through Monitoring & Review; envelopes and custody chain; secret numbers; war-room board; mercy overlay; result approval and hand-off to IT; grievances and amendments; exam timetable, halls, seat numbers, invigilation rota, paper checklist, accommodations, cheating reports | All CTL ACs; REG-AC12, AC13, AC15; E2E-8, E2E-9 (clinic step stubbed until Phase 11) |
| **8. Staff affairs and financial affairs** | B1, B2 | Staff files, leave, promotions, statements, deadline radar, external-file board; budget chapters and jars, availability light and commitments, disbursement journey, entitlements, fees, advances, reconciliation, Dean's money page | All HR and FIN ACs; E2E-4, E2E-5 |
| **9. Procurement and warehouses** | B3 | Needs and plan, stores-first check, method advisor and approval matrix, committees, receipt and inspection, stock ledger and vouchers, assets and QR identity cards, custody, stocktake, stagnant items and disposal | All PRW ACs; E2E-6, E2E-7 complete, E2E-12 (the Library line answered through the manual fallback until Phase 10) |
| **10. Postgraduate, research, cultural relations, library** | B7 | Thesis journey and legal clock, supervision seats, council path memos, publication rewards, missions follow-up, library clearance | All PGR ACs; E2E-10, E2E-11, E2E-12 complete |
| **11. Student life, medical, alumni, community, green office, crisis, protected support** | B9 | Activities and union, solidarity aid, Minimal Health Card and excuse outcomes, alumni and partners, field training, community plan, green scoreboard, crisis and emergency report, protected-support cases | All SLC ACs; E2E-2 and E2E-9 complete with the real clinic and fee providers, E2E-13 |
| **12. Quality, legal, data protection and leadership views** | A2 §§4.8–4.10 and related rules; all chapters' §9 | Standards and evidence shelf with automatic evidence rules; course files; surveys; audits; improvement board; legal register; DPO console; bottleneck map; the leadership content of the role-home zones and of the «إدارة الكلية» hub (UX-R3) for the Dean, Vice Deans, Faculty Secretary and unit heads, with no new dashboard template; every chapter's reports and KPIs | Remaining REQ rules; E2E-15, E2E-16 |
| **13. Hardening and hand-over** | C, D | Full E2E suite on the demo organization; accessibility and RTL audit of every screen against the Part C checklist; performance checks of D5; security review of authorization tests; Arabic proofreading of all strings; trial mode; Arabic admin guide and one-page role cards; final `TRACEABILITY.md` | Global Definition of Done (E3); UX-AC1–AC35 audited on every screen; all sixteen journeys green in one run |

Dependencies on later phases are implemented through the provider interfaces of D1.6 with their neutral fallbacks, then replaced by the real provider when its phase ships — the fallback stays for organizations that keep the unit switched off. List every such interface in `PROGRESS.md` under "stubs" (consumer phase, provider phase, fallback in use) and re-run the consumer's acceptance criteria when the real provider replaces it. Known cases beyond those named in the table: fee and medical-fitness signals (Phases 4–5, real in 8 and 11); results for rollover and transcripts (4, real in 5 and 7); the Publication entity of B7, created with its fields in Phase 8 for promotion files (real screens in 10); defence data for supervision rewards (8, real in 10).

## E3. Definition of Done (applies to every phase)
1. Migrations apply on a fresh database and on the existing development data, and roll back cleanly (where the migration tool has no down step, a tested rollback script or snapshot-restore procedure recorded in `DISCOVERY.md` counts). Changes to existing tables are additive only.
2. Type-check, lint and the full existing test suite show no failure that is absent from the Phase 0 baseline in `DISCOVERY.md`; no existing test was deleted or weakened, and failures that predate this work are reported, not repaired by rewriting unrelated code.
3. Every rule ID and acceptance-criteria ID in the phase's scope has at least one automated test named with that ID — or, where automation is impossible (formal-register microcopy, screen-reader pronunciation, the manual part of the WCAG audit, a `[LAW]` text that is only displayed), a dated manual check recorded against the ID — and `TRACEABILITY.md` is updated.
4. Authorization tests exist for every new endpoint: allowed persona, forbidden persona, other-unit persona, other-organization persona and, where a Delegation can reach the endpoint, delegate after expiry.
5. Every new screen uses only Part C templates and components, passes the Part C acceptance checklist, has loading, empty and error states, works at 1366×768 and on a phone, and adds no console error or warning to the Phase 0 baseline.
6. All user-facing text is Arabic through the i18n layer, proofread, in the formal administrative register; no English leaks into the Arabic UI.
7. Every state transition writes the audit trail and, where the applicant is concerned, a timeline entry and a notification in the wording of the owning chapter.
8. Seed data for the phase loads idempotently; the demo organization exercises the phase's features.
9. With the feature flag off, the product behaves exactly as before the phase.
10. `PROGRESS.md` and `OPEN_QUESTIONS.md` are current; no hidden TODOs.

## E4. Test strategy
- **Rules** (`*-R…`): unit tests around pure rule functions fed by settings — test the seeded value and at least one changed value to prove configurability.
- **State machines**: for every entity with statuses, a table-driven test of all allowed transitions and a property test that no sequence of allowed actions produces a request without exactly one holder (REQ-R1) or an entity stuck in a state that has no outgoing transition and is not an end state of its chain as the owning chapter writes it (record each entity's end states in `TRACEABILITY.md`).
- **Workflows** (`*-AC…`): integration tests through the real API with personas from the demo organization.
- **Journeys** (E2E-1…16): browser-level tests in Arabic RTL, written with the project's end-to-end framework; if it has none, add one standard tool for the stack, record the choice in `DISCOVERY.md` and keep it out of the production bundle.
- **Security**: the authorization matrix of E3.4; sensitivity tests proving `restricted` data is masked and `vault` data is absent from lists, search, exports, notifications and logs.
- **Regression**: snapshot tests for every printable document; a check that every i18n key used exists in Arabic.
- **Accessibility**: automated checks plus keyboard-only walkthroughs of each screen template.

## E5. What "finished" looks like
A founding admin with no training sets up a faculty in about fifteen minutes; an employee who has never used the system receives, completes and refers a request without help; a student follows a request like a parcel; the Dean sees the whole faculty on one screen; and every number, deadline and legal value on any screen can be traced to a setting, a rule ID and a test.
