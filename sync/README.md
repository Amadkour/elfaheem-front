# sync/ — Alfaheem on top of NextBrain

This folder exists only in Alfaheem (never in NextBrain), so it never conflicts. Decisions: `docs/DECISIONS_ALFAHEEM.md`.

| File | What |
|---|---|
| `identity.env` | Every Alfaheem value: names, application id, domain, certificate pins, App Links fingerprints, splash colours, server folder. |
| `keep_paths.txt` | Files where Alfaheem's copy always wins (Firebase files, the original images, the generated icons and splash images). |
| `brand_assets.txt` | NextBrain brand images Alfaheem never drew; each is generated from the Alfaheem logo. |
| `hooks.py` | the mechanism for one-line Alfaheem hooks in shared files and landing colour rules (none in use: A-007 became NextBrain's D-949), plus the check that the landing has no fixed upstream colour; used by the two scripts below. |
| `apply_identity.py` | Writes `identity.env` over a freshly merged tree. Idempotent (`--check` shows what it would change). |
| `kit_palette_alfaheem.py` | Alfaheem's redesign kit palette (A-008): the reference values of `docs/redesign/KIT_PALETTE_DOWNSTREAM.md` through the upstream rules, contrast fixes listed there. `apply_identity.py` writes it into `tool/redesign/kit_palette.json`, `kit_palette_defaults.dart` and `app_theme.dart`; `--write-back ../back/sync/kit_palette_alfaheem.json` hands it to the backend. |
| `translation_alfaheem.json` | Alfaheem's own wording (Saudi dialect) per key, `{"key": {"ar": "...", "base_ar": "<the NextBrain wording it replaced>"}}`; `apply_identity.py` writes it into `assets/translation.json` (idempotent, warns when upstream rewrote a line), `check_identity.py` fails on a dead key. |
| `inline_strings_alfaheem.json` | Saudi wording for Arabic literals inside Dart files (A-012: the proctor screens' `t(ar, en)` maps and word tables), `{"<file>": {"<NextBrain literal>": "<Alfaheem literal>"}}`; `apply_identity.py` rewrites them, `check_identity.py` fails on one not applied or dead. |
| `seed_translation_overrides.py` | `<old-ref> <new-ref> [--write]`: run before `apply_identity` in every sync; a key NextBrain reworded and Alfaheem has no override for keeps its OLD wording (seeded), an overridden one only warns. |
| `gen_brand_assets.py` | Generates the brand images (splash art, `assets/icon/*`, `logo_mark.png`, web PWA splash, landing icons, og image, the offline page's inline logo). |
| `post_merge.sh` | `apply_identity` → `gen_brand_assets` → `flutter pub get` → `flutter_launcher_icons` → `flutter_native_splash` → `apply_identity` → `check_identity`. |
| `check_identity.py` | The gate: NextBrain's name, domain, ids, Firebase project, pins and images; allow-list in `check_allow.txt`. |
| `sync.sh` | The whole sync; stops with the merge uncommitted for review. |

## A sync

```bash
git checkout production && git checkout -b sync/nextbrain-<date>
sync/sync.sh                      # or sync/sync.sh <nextbrain-commit or branch>; MSYS_NO_PATHCONV is set inside (Git Bash)
# review: git diff --cached --stat ; the gate printed "0 problem(s)"
flutter analyze --no-fatal-infos --fatal-warnings
flutter test test/org/ test/export/ test/ui/ test/auth/ test/access/ test/admin/ test/perf/ test/contract/
MSYS_NO_PATHCONV=1 flutter build web --release --base-href /app/
(cd landing && npm ci && npm run build)
git add -A && git commit          # then review, merge into production, push (by hand)
```

The remote is fetch-only: `git remote add nextbrain D:/platform/nextbrain/nextbrain-front` then
`git remote set-url --push nextbrain DISABLED`. Never add an Alfaheem remote to a NextBrain checkout.

When the gate fails:
- a NextBrain name or domain in a new file: let `apply_identity.py` handle it (extend its rules), or, when it must
  stay (an internal name, history), add a line to `check_allow.txt` with the reason;
- an image in neither list: a new NextBrain brand image. Generate it from the Alfaheem logo in
  `gen_brand_assets.py` and add it to `brand_assets.txt` (a non-brand image goes in `keep_paths.txt` only if
  Alfaheem has its own copy; otherwise list it in `brand_assets.txt` with a generator).

## Firebase (A-006): project alfaheem-d3c8f

Wired 2026-11-14. The client configs are kept files (`keep_paths.txt`); the merged files that carry Firebase ids are
rewritten by `apply_identity.py` from the `FIREBASE_*` values in `identity.env`:
- `web/firebase-messaging-sw.js`, `firebase.json` (from `lib/firebase_options.dart`: re-run after `flutterfire configure`)
- `ios/Runner/Info.plist`: the Firebase Auth URL scheme (`FIREBASE_IOS_APP_ID`) and, when set,
  `FIREBASE_IOS_REVERSED_CLIENT_ID` for Google sign-in
- `lib/features/messaging/notification/notification_service.dart`: `webPushVapidKey` (`FIREBASE_WEB_VAPID_KEY`; an empty
  value skips web push)

Still owed by the owner: the iOS OAuth client, the server's FCM service account (backend
`.env.production`).
