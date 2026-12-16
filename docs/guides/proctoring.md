# Proctoring (exam hall)

The exam hall's rules, settings, device check, pulse, evidence and teacher report are described in
`lib/features/exams/CLAUDE.md` (proctor Phase B, D-2403 – D-2414) and the server contract
`../back/docs/proctor/CONTRACT.md`. This guide holds the parts that cross both repositories.

## The phone as the camera / microphone (companion v2)

Decisions D-2450 – D-2454 (`../back/docs/DECISIONS.md`); contract `../back/docs/companion/CONTRACT.md`; plan
`D:/platform/COMPANION_DEVICE_PLAN.md`. Switches: `exam.proctor.companion` (the exam hall part), `live.companion` (the
whole companion), `live.companion.guest_join` (phones that are not signed in).

### The flow

1. The device check (`lib/features/exams/proctor/device_check_screen.dart`) finds no camera / microphone, an insecure
   page, or a camera that stays in use / blocked: `MissingDeviceChoiceCard` offers "Stay here and use your phone as
   the camera / microphone" (choice B). Choice A ("Open the exam on your phone", the handoff) is wave 3 and answers
   409 `handoff_unavailable` until the exam pass ships.
2. The laptop calls `POST /api/v1/companion/exam/{exam_id}` (C9): a pending link with a QR secret, a 6-digit code and
   `viewer`, the laptop's subscribe-only LiveKit pass for the private room `examcam_<exam>_<hex>` (2 participants).
3. The phone:
   - signed in to the same account (app or browser): the ring or the QR opens the incoming prompt; Accept joins;
   - not signed in: `alfheemacademy.com/k` (or the QR) opens `CompanionGuestPage`; the phone shows a two-digit number,
     the laptop shows the phone's label and three numbers, the student taps the same one (only the laptop may approve).
4. The "everything works" step: the phone's picture, exactly one face, the mic bar moving, the link's round trip under
   800 ms. The device check sends `camera` / `mic` as `{ok: true, via: "companion", link_id}`; the start sends
   `companion_link_id` (only to an engine that shows the companion options).
5. The sitting: the face / evidence pipeline reads the phone's track like a local camera. The pill says "Camera: your
   phone". A drop shows "Reconnecting…" with the server's `grace_left`; past the grace the ENGINE writes
   `companion_lost` and answers the action (default a flag, max 3). The app never locks itself. A phone gone for good:
   "Link another phone" (`POST /attempts/{aid}/companion`, E4).
6. The attempt ends: the core ends the link (`attempt_ended`) and the phone page closes itself.

### What the server keeps (the capture promise, D-2454)

- No video and no sound are ever stored: no route takes audio or video, and no egress (recording) runs on an
  `examcam_` room. The phone's token publishes only; the laptop's only subscribes.
- Photos follow the exam's frozen settings: one at the start, then only at a counted face event or the lock, at most
  `max_photos`, kept `retention_days` (60), seen only by exam managers and platform admins.
- The always-visible chip (`ProctorStatusPill` on the laptop, the same chip on the phone page) and its panel "What do
  we record?" (`capture_info_sheet.dart`) are written from `attempt.proctoring.capture` (`capture_facts.dart`), never
  from fixed text; an older engine without `capture` gets a safe generic text.

### Not done yet

- The consent text does not mention the phone camera: the default text is versioned and hashed, so a new line means a
  version 3 that every student accepts again (owner decision).
- The platform exam policy (`features/exams/proctor_policy.py`) has no `companion` section yet; the engine's own
  defaults apply (`allowed` true, grace 20 s, max 3, `flag`).
- Choice A (open the exam on the phone, the exam pass) is wave 3 (K13 – K16).
