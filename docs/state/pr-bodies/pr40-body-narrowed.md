## Bug

Tapping the Meeting Finder card sat dead for up to ~5 s — the user could keep scrolling, then the screen suddenly switched to the finder. No haptic, no spinner, nothing.

## Root cause (verified in code)

`_openMeetings()` in `lib/screens/dashboard_screen.dart` did all of this *before* navigating:

- `await _resolveLocation()` — a GPS fix with an 8 s timeout, plus a permission prompt
- `await _meetingFinder.findNearbyMeetings(...)` — fast on a warm cache, but on an empty cache it runs `refresh()`, which fetches the TSML feeds **sequentially** (25 s timeout each), and the call was repeated unfiltered when the first call came back empty
- only then `_push(MeetingMapScreen(...))`

The same blocking pattern lived in three more places: the spotlight card's "Find meetings" and "View on Map" buttons (`_openMeetingMap`, which also bypassed `_push` entirely — no haptic, no double-tap guard) and the SOS sheet's "Nearest Meetings". Double-taps during the wait could also stack duplicate map screens, since the 600 ms guard only applies at push time.

## Fix (narrowed 18 Nov — rebased onto main `86d119f`)

The first version of this PR also deleted the `initialMeetings` parameter, on the finding that `MeetingMapScreen` never read it. That finding is stale: main's Atlas work (#41/#42) gave the screen a real seeded fast path (`initialUserPosition` + `initialMeetings` → skip loading) and the Atlas cancellation test depends on it. So this version keeps the parameter, the fast path, and both navigator tests untouched, and fixes only the bug:

- All three dashboard entry points navigate **instantly** through `_push` — the tap registers at once (haptic tick + 600 ms double-tap guard). They pass `initialMeetings: const []`, so the map screen takes its normal staged loading path ("Finding you…" / "Fetching meetings…").
- Deleted the dashboard's now-unused `_resolveLocation` + `_defaultCenter` (the map screen's own location handling stays).
- New `lib/widgets/footprint_trail.dart`: footprints pulse in sequence, left-right-left, drawn in code (no image assets, no new deps, theme-aware, static at full opacity under reduced motion). It replaces the generic explore icon in `MeetingMapScreen._buildLoading`, keeping the stage labels, progress bar, and skeleton rows.
- New `test/footprint_trail_test.dart`: five footprints render, the wave animates, reduced motion renders static, and the map screen's loading view shows the trail.

## Verification / limits — read before merging

- Diff-reviewed against main `86d119f`. The earlier CI failure (run 43590769905, `flutter analyze` failing on one unused-variable warning for `sampleMeeting`) is addressed by this narrowing: the variable's use is untouched, and no test file changes at all.
- **No Flutter SDK on the authoring machine, so `flutter analyze` and the tests could not be run locally. CI is the gate for this PR.** It stays draft until CI is green.
- Still needs a real-device smoke test on the Moto G: tap Meeting Finder and confirm the map screen opens at once with the footprint trail, then loads meetings as before.
