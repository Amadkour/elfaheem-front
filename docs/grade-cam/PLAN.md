# Grade Cam — camera grade entry (رصد الدرجات) and grade review (مراجعة الدرجات)

Branch `feature/grade-cam` in both repos (front `D:/platform/nextbrain/_wt/gc-front`, back `D:/platform/nextbrain/_wt/gc-back`),
from origin/production (front e76f05488, back 331b8857). Decisions D-2340 and up, alembic 0232 and up (0231 is reserved by
the teacher-home-2 session; chain on production's head at rebase time). Tracker: `docs/grade-cam/PROGRESS.md`.

## 1. What exists today, and why it is not enough

- `lib/features/exams/marks/` + engine `exam_engine/services/mark_sessions.py` / `mlkit/marksheet/`: camera grade review
  of paper covers, with the built-in Menoufia cover template (`menoufia_cover`, D-357). The phone only captures; every
  photo goes to the server, which registers the page, cuts the cells and reads digits with `digits-cnn` (ONNX, 21
  classes w0-9 / a0-9 / blank, 28×28, MNIST + MADBase).
- Measured in D-357 on this exact cover: 95 % registered, **degree right 70 %, auto-accepted right 23 %**, accepted wrong
  0, seat number linked 4 %. The server needs **4–12 s per sheet**, is online only, does not read the written subtotal or
  the large total box, and does not use the arithmetic as evidence.
- So the safety rule (fail to a person) works, but a person would see 3 of every 4 covers. The brief wants about one
  second per clean cover and the "نيو" rhythm. That needs a new pipeline, not a tweak.

Kept and reused: `OmrCamera` (flutter_webrtc camera, no camera package), `AutoCaptureGate`, the session audit model,
the Export Studio writers (xlsx by hand on `archive` 4: no `excel` package), `digits-cnn` training code (`mlops/learning/
train_digits.py`) and its augmentation. Nothing is deleted: the old mark sessions stay for custom templates.

## 2. The cover (from `D:/platform/nextbrain/exams/bubble cover.pdf`)

A fixed printed table on the left half, columns «السؤال | الدرجة | المصحح»; the mark is in the **middle column**:
rows الأول … العاشر (10 questions), مجموع التحريري, أعمال السنة, عملي وشفهي, مجموع الدرجات. A separate large box
«مجموع الدرجات» on the right, «مجموع الدرجات (كتابة)» in words under the table (ignored), seat number on the lower
slanted rule of the flap (رقم الجلوس, D-357).

Read: seat number, Q1…Qn (n from the session setup), written, coursework, practical/oral (when the session uses it),
total in the table, total in the big box. Checks (every one is independent evidence):

```
C1  ΣQi            = written
C2  written + cw (+ practical) = total_table
C3  total_table    = total_box          (when the big box is filled)
C4  every value    ≤ its maximum, ≥ 0;  Σ maxQ ≥ written
```

## 3. Recognition approach (to be confirmed by phase 0 numbers)

**On-device first, the platform's own server as the fallback. No external service.** Three candidates are measured
on the same dataset before the choice is final:

| | where | how |
|---|---|---|
| A | server (today) | `mlkit.marksheet` register + segmentation + `digits-cnn` |
| B | phone | fixed-template registration in Dart (the table's ruled lines) → one crop per cell → **cell-number model**: a tiny CRNN + CTC over the whole cell (digits ٠-٩/0-9 in 20 classes, plus `.`/`½` and blank), ONNX Runtime mobile, INT8 |
| C | phone | same registration, connected-component split + the existing `digits-cnn` per glyph |

Why B is the lead candidate: marks are multi-digit numbers with no digit boxes (12, 87, ٣٥), and D-357 showed that cutting
them into glyphs is where reading fails (14 → 4, 7.5 → 75). A CTC model reads the whole cell, so it never has to cut. It is
trained on synthetic cells built from MNIST + MADBase glyphs with ballpoint colours (black / blue / red), pencil graphite,
cell-border remnants, the printed «…» dots, slant and capture noise — the same generator as the dataset below, with
**different writers held out for testing** (CMATERdb Arabic numerals and USPS digits never enter training).

Web has no on-device model: the web app uses the server path (A or a server copy of B). The web is not the target device.

## 4. Verification logic (owned by the lead; reviewed by an independent agent)

Every cell yields its top-k readings with calibrated probabilities (k ≤ 4, plus «empty» and «unreadable»).

1. **Joint decoding.** Enumerate the combinations of cell candidates (pruned beam, at most a few thousand) and keep those
   that satisfy C1–C4. Score = product of probabilities.
2. **Auto-accept** only when ALL hold: (a) the best consistent combination is the top-1 reading of every cell, (b) every
   cell's top-1 probability ≥ `cell_min` (tuned per field), (c) the second consistent combination is weaker by a margin
   `≥ joint_margin`, (d) the seat number is accepted (below), (e) in review mode, the row matches the sheet. The arithmetic
   is the independent check: one misread digit breaks a sum, unless another misread cancels it exactly. (c) blocks that
   case: if a different consistent reading is also plausible, a person decides.
3. **Pitfall guard.** A cell whose top two candidates are a known confusion pair (٠/dot, ٥/0, ٢/٣, ٦/7, ١/1, 1/7, ٤/٤-variant)
   needs the arithmetic to choose between them; it never auto-accepts on confidence alone when the pair's runner-up is ≥ 5 %.
4. **Seat number.** Digit string read by the same model. Review mode: matched against the sheet's codes with the roster
   lattice idea of D-357 (exact match or a unique code within the model's own uncertainty). Entry mode: accepted only at
   high per-digit confidence; otherwise the person types or confirms it. Edit distance 1 to a sheet code → «هل تقصد …؟».
5. **Thresholds** are tuned on one seed and reported on untouched seeds with a safety buffer, as in D-357. The release
   bar: **0 wrong auto-accepted cells in every held-out run**; the auto rate is what we then maximise.

Outcomes per cover: `clean` (نيو) · `needs_look` (one cell or the seat number, cropped image + candidates) ·
`arith_error` (consistent readings exist only if the cover itself is wrong: shows the computed sum vs the written figure;
"misread → correct" or "real error → errors list") · `mismatch` (review mode: which mark, cover vs sheet, crop;
اعتمد الشيت / اعتمد الورقة / القراءة غلط) · `not_in_sheet` (إضافة / تجاهل + suggestion) · `duplicate`.

Half marks: a `.5` / `½` reading is allowed only when the session enables half marks; otherwise it is `needs_look`.

## 5. Capture loop (phone)

Camera open for the whole session (`OmrCamera`), preview frames sampled at ~6–8 fps at low resolution:
steadiness (frame difference over ~300 ms) → cover found (the table's ruled-line signature) → sharpness (Laplacian
variance on the table region) → glare (saturated blobs over a cell) → **capture** one full-resolution still → register →
read → decide. After a capture the loop waits for the scene to change (table gone or a different seat-number/ink
fingerprint) before arming again, so a cover is never captured twice. Torch toggle, manual capture, pause. Sounds:
«نيو» (recorded short voice clip) for clean, a distinct two-tone + vibration for any problem (`audioplayers` is already in
the pubspec; haptics via `HapticFeedback`).

Budget for a clean cover, steady → نيو, mid-range Android: capture 250 ms, registration 150 ms, 15–17 cells × model ≈
150 ms, decoding < 10 ms, save 30 ms → **≈ 0.6 s**, target ≤ 1 s, measured on a real phone and reported.

Session state is a local encrypted store (the app's existing secure storage key + a session file), written after every
cover: rows, per-cover photo (JPEG ~150 KB, local), crops, audit log (who = the signed-in account, when, old → new),
undo stack. Resume reopens the last session exactly. Background sync to the platform's own server when online:
rows + audit log (not the photos unless the user exports a report), so the record is not only on one phone.

## 6. Product surface

- Profile → Exams tab (`lib/features/profile/profile_screen.dart`, section id `exams`): two entries «رصد الدرجات» and
  «مراجعة الدرجات», for every non-student account. The server refuses students (403) on every grade-cam route.
- Admin control: kill switch `exam.grade_cam` in the feature catalog (off for everyone), plus a **per-user access list**
  (new, the platform has no per-user layer yet): mode `all` / `only_listed` / `all_except_listed`, edited on the super
  admin's feature page for this key. Stored in a new table, enforced in the same dependency as the role check, and
  reflected in the user's disable list so the entries vanish.
- Setup (one screen): subject, number of questions, max per question (one value or per question), max coursework,
  practical/oral on/off + max, half marks on/off.
- Main screen: camera, counter, last result card, few large buttons, shown only when needed. Covers list with status,
  reopen and correct any cover. Undo last action.
- Review mode upload: xlsx or csv; column mapping screen with guesses from headers (Arabic/English synonyms + value
  shape); export in the original format; report (xlsx: changes, cover errors, codes never scanned).
- Entry mode export: xlsx (code, written, coursework, total, status), via the Export Studio sheet.

## 7. Phases and tasks (each task is self-contained; small models build, the lead reviews)

Phase 0 — measure (before the approach is final)
- T0.1 dataset generator (back `bench/gradecam/`): filled covers on the real blank, mixed scripts, pen colours, pencil,
  deliberate cover errors, sample sheets with shuffled columns + planted mismatches, held-out writer sources.
- T0.2 bench harness: per field accuracy, auto-rate, wrong-auto, ms per cover; candidate A now.
- T0.3 train the cell-number CTC model (candidate B) + export ONNX INT8; candidate C via the existing CNN.
- T0.4 lead: compare A / B / C, write D-2340 with the numbers.

Phase 1 — pure logic (front, Dart, no UI) — parallel with phase 0
- T1.1 `grade_cam_rules.dart`: setup model, C1–C4, joint decoding, accept rule, outcomes. Exhaustive tests.
- T1.2 `grade_cam_sheet.dart`: xlsx/csv read and write (on `archive` 4), column guessing, code matching with edit-distance
  suggestions, change log, report. Tests.
- T1.3 `grade_cam_session.dart`: session store, autosave, resume, audit log, undo. Tests.

Phase 2 — vision on device
- T2.1 registration + cell cropping in Dart for the cover template (parity test against the Python reference on dataset images).
- T2.2 model runtime (ONNX Runtime mobile package, checked for pubspec downgrades) + preprocessing parity tests.
- T2.3 capture loop: steadiness, sharpness, glare, scene-change re-arm (pure functions over grayscale frames + tests).

Phase 3 — server
- T3.1 routes `/api/v1/grade-cam/…`: access check (non-student + kill switch + per-user list), session sync, audit log;
  migration 0232+; e2e tests incl. student 403. Feature catalog key, features guide entry, contract snapshots.
- T3.2 per-user access list: model, admin API, admin UI on the feature page.

Phase 4 — screens: setup, camera main screen, problem dialogs, covers list, mapping screen, export. Layout harness
(320×640 … 1400×900, ar/en, text scale 1.3), help ids, translation keys.

Phase 5 — acceptance: independent review of the verification logic, held-out accuracy per field, phone timing, user guide
(Arabic, one page), report. Merge to production after rebasing on the teacher-home-2 session's merge, deploy NextBrain,
then sync and deploy Alfaheem.

## 8. Honest limits

The dataset is synthetic: glyphs from public datasets drawn onto the real cover. It measures the pipeline and gives an
upper bound for real handwriting. Before relying on it in a real control room, 20–30 real filled covers should be
photographed and run once; the bench takes a folder of photos plus a JSON of true values for exactly this.
