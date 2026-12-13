// lib/features/records/guest_video_guard_stub.dart — the guest video page's browser guards (guest_video_guard_web.dart)
// do nothing outside a browser: the phone apps black the screen instead (ScreenSecurity, D-083).

/// The page opened.
void armGuestVideoGuard() {}

/// A player was made.
void hardenGuestVideos() {}

/// The page closed.
void disarmGuestVideoGuard() {}
