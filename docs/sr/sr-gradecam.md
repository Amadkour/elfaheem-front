## D-2866 — Grade Cam on the web with the phone as the camera (X4 front; server D-2881)

A computer has no camera and no reader, so the Grade Cam home on the web (entry mode) gets a primary card «استخدم
كاميرا هاتفك». The teacher sets the session up on the web; it is saved with `setup.linked = true`
(`PUT /grade-cam/sessions/{client_id}`; a 409 `session_linked` there means "already linked", not an error), and
`POST …/link {device: web, state: waiting}` asks the phone of the same account (push + `grade_cam_link` event).
Same account on both devices is the trust: there is no code to type.

- **Phone.** `GcLinkIncoming` (started in `main.dart`) shows «افتح الكاميرا لرصد الدرجات» on the `waiting` event; the
  visible push opens `AppNavigator` module `grade_cam_link` / `grade_cam` with `client_id`; the phone's Grade Cam home
  shows «جلسة مفتوحة على حاسوبك» for a linked session the web still holds. `GcLinkPhonePage` reads the session from the
  server, keeps it on the phone like any other session, and opens the normal camera screen (keeps the screen awake;
  a line under the counter says linked · sending · offline). `exams.grade_cam.link` (`/grade-cam/link/:clientId`,
  QR `/s/page/exams.grade_cam.link?clientId=`, a path the apps claim) opens the camera in the app, the live sheet on a
  computer, and «قراءة الأغلفة تحتاج إلى التطبيق» + Get the app in a phone's browser.
- **One cover at a time, never lost, never doubled.** `GcLinkSync` diffs the session after every change and queues
  the changed cover (or its removal) in `GcOutbox` with the next `rev`: kept in shared preferences (a killed app resends
  it), one queued change per cover (the newer replaces it), sent in order, backoff 1 → 30 s while offline, retried at
  once when the network is back; 422 / 409 drop the op and re-read the session; 404 without our code / 405 (an older
  server), 403 and `session_not_found` stop the queue (kept on disk) and the page says why. A server cover replaces
  the local one when its rev is not lower and no local change is queued; tombstones remove; applying never queues.
  A linked session never runs the whole-document save (`GcSession.linked`).
- **The web page** mirrors the session in the tab (the existing cover / finish / export pages work on it, so a wrong
  mark is fixed on either device). It waits with `EventOrPoll` on `grade_cam_cover` (an event whose version is not above
  the last seen one is a duplicate and reads nothing; a 5 s poll only while the stream is down, 20 s while it is up)
  and re-reads on an ack that skips versions. States with their words and one action: waiting, connected, scanning,
  lost (the phone went silent: «الهاتف غير متصل — ستصل الدرجات عند عودة الاتصال»), closed on the phone, unknown («تعذّر
  معرفة حالة الهاتف», a Redis outage is never an error), this computer offline (banner, re-read on reconnect),
  switched off (`exam.grade_cam.phone_link`), not on this server yet, another tab took it (each tab sends a `tab` id
  with its link state; an event or reply naming another tab ends this one, «استخدمها هنا» takes it back), the session
  is gone, idle 2 h (the link is closed, «اربط الهاتف مرة أخرى»). No phone answer 15 s after `waiting`: the QR becomes the
  main card. A beat every 30 s renews the link (TTL 90 s on the server). Finishing on the web closes the link; the
  phone says «أُنهيت الجلسة على حاسوبك».
- **Scope.** Entry mode only: review mode needs the sheet file on the phone (a later round). The covers carry no photos
  (they stay on the phone that took them).

Contract (sr-back D-2881, FLUTTER_API_CHANGES 2026-12-23): cover bodies are the `CoverIn` fields + `rev` (+ `sheet_row`);
`DELETE …/covers/{id}?rev=`; the upsert answer's `cover_rev` above ours (`applied: false`) re-reads the session; the
link reply `{device, state, peer: {device, state|null|unknown}, linked, pushed}` (a null peer = not there, read as
`waiting`; `pushed: false` on the web's `waiting` = no phone to push to → the QR at once); the server pushes only on the
change to `waiting`, so «اطلب من الهاتف مرة أخرى» steps through `closed`; the list's `linked` flag drives the home
cards; the push data `{module: grade_cam_link, client_id, mode, title}` opens the camera. The server does not echo the
web's `tab` id, so the "another tab" state never triggers today; two tabs of one session both mirror it correctly
(each follows the same events), the one cost is that a tab that closes sends `closed` and the other one's next
`waiting` beat asks the phone again.
