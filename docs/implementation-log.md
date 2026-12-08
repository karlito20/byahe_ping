# Implementation log

This log records implementation decisions and validation for Byahe Ping.

## 2026-11-29 — Project bootstrap

- Added Riverpod as the app-level provider scope and initialized Firebase from
  the existing Android Firebase options before rendering.
- Replaced the starter UI with a minimal Byahe Ping app shell. Kept
  `material_ui` as a direct dependency because this Flutter SDK recommends it
  instead of `flutter/material.dart`.
- Added `config/local.example.json` and Git-ignored `config/local.json` for
  local ORS configuration; no API key was written to the repository.
- Validation: `flutter analyze` and `flutter build apk --debug` passed. The
  user manually confirmed the app displayed the shell text in an emulator.

## 2026-11-29 — Email/password authentication

- Added registration, sign-in, password reset, and sign-out using Firebase
  Authentication, with Riverpod auth-state routing between the auth form and a
  signed-in screen.
- New accounts receive a private `/users/{uid}` Firestore profile. Rules allow
  only that user to read or create/update their profile; deletes and collection
  listing are denied. Nested collections remain denied until their feature
  rules are added. Added the rules path to `firebase.json`; the user later
  confirmed deploying the rules.
- Validation: `flutter analyze`, `flutter build apk --debug`, and Firebase
  Firestore emulator startup with these rules passed. The emulator required
  the installed Java 25 runtime; the default Java 17 runtime is too old for the
  current Firebase CLI. There is no Flutter `test/` directory yet, and no
  account was created against the production project.
- No billing or premium purchase implementation is in scope.

## 2026-11-29 — Route planning and saved routes

- Added Flutter Map with OpenStreetMap tile attribution. Origin and destination
  are set by tapping the map; no GPS permission or location tracking is used.
- Added a dedicated OpenRouteService client for the HEIGIT-hosted
  `driving-car/geojson` endpoint. It sends longitude/latitude pairs, handles
  missing keys, HTTP errors, malformed replies, connection errors, and timeouts.
  The app labels results as road suggestions rather than transit routes.
- Added route saving, listing, reopening, and deletion in the authenticated
  user's `/users/{uid}/savedRoutes` subcollection. Firestore rules scope these
  operations to the owning UID and validate the saved-route document shape.
- The three-route free limit is checked by the client repository; the current
  Firestore rules do not make that count authoritative against a modified
  client.
- Validation: Dart analyzer reported no issues, all three focused ORS service
  tests passed, the Android debug APK built, and the Firestore emulator loaded
  the updated rules. At implementation time, deployment was still pending.
- `config/local.json` is absent, so no ORS request was sent and the key has not
  been read or stored. Add the key locally before testing route generation.
- Follow-up user verification: deployed the route rules, added the local ORS
  key, and confirmed sign-in, route selection, ORS route generation, and saved
  route viewing in the emulator.

## 2026-11-29 — Commute monitoring and alerts

- Added saved-route launch into a commute screen with start, pause, resume, and
  end controls. Location access is requested in context; background monitoring
  requires the user to enable “Allow all the time” in Android settings.
- Uses Geolocator 14.1.2's Android foreground location notification and wake
  lock, with `flutter_local_notifications` 23.0.4 for destination and deviation
  alerts (sound and vibration). It does not use a separate foreground-task
  plugin or request exact alarms / battery-optimization exemptions.
- `RouteMonitor` calculates destination and polyline distance, alerts within
  500 m of the destination, and requires three consecutive readings more than
  150 m from the route before alerting. These thresholds are defaults pending
  alert settings.
- Android permissions were added for coarse/fine/background location,
  location foreground service, notifications, and vibration. The notifications
  plugin requires compile SDK 37 and core-library desugaring; target SDK was
  not changed.
- Validation: analyzer reported no issues, all six feature tests passed, and
  the Android debug APK built. No Android emulator was attached for live GPS,
  background, notification, or vibration testing.
- The active session is held in the running app process. Force-stopping the app
  ends monitoring; commute-history persistence is not implemented yet.

## 2026-12-03 — Settings, history, premium placeholder, Android 11+

- Added the alert settings interface for destination radius, route deviation
  distance, consecutive readings, sound, and vibration; settings are loaded and
  saved at `/users/{uid}/settings/alerts` and applied when a commute starts.
- Completed commutes now save route, start time, duration, distance, and alert
  count to `/users/{uid}/commuteHistory`; added a history list.
- Added a Premium information screen. Unlock and restore buttons intentionally
  have no operation; there is no payment or premium-entitlement implementation.
- Set Android `minSdk` to 30 (Android 11+). The existing compile SDK/desugaring
  requirements remain in place.
- Updated Firestore rules to validate private alert settings and append-only
  commute history. Deploy the updated `firestore.rules` before using settings
  saves or commute history on the production database.
- Per user request, no unit tests, physical-device tests, or emulator GPS /
  notification checks were run for this increment.
- Compile checks only: `flutter analyze` reported no diagnostics and
  `flutter build apk --debug` succeeded with Android API 30 as the minimum.

## 2026-12-03 — Navigation, account settings, alert previews

- Replaced home-only access with a persistent bottom navigation bar for Home,
  Routes, History, Alerts, and Account.
- Added Account settings for editing the Firestore profile display name,
  requesting a password reset email, opening the Premium information page, and
  signing out.
- Added destination and route-deviation preview buttons to Alert Settings.
  Foreground alerts use a draggable in-app bottom sheet with enabled system
  sound/haptics; commute alerts received while the app is not resumed use the
  regular Android local notification with the saved sound/vibration choices.
- Compile checks only: analyzer reported no diagnostics and the Android debug
  APK built. No automated or device interaction tests were run.

## 2026-12-08 — GPS location, place search, commute map

- Route planning now requests foreground location on entry, recenters to the
  first available GPS fix, continuously updates a heading-arrow user marker,
  offers an explicit “Use my location” origin action, and provides a recenter
  button after manual map movement.
- Added place search via the HEIGIT OpenRouteService geocoding endpoint with a
  Philippines country boundary; results can set whichever route point is
  selected.
- Commute monitoring now gets a current fix before subscribing to updates,
  follows the live location until the user pans, and shows remaining distance
  along the route, approximate ETA, arrival clock time, and distance from route.
  ETA extrapolates the original ORS route time and does not include live traffic.
- Verified the built merged Android manifest includes background location,
  notification, location foreground-service permissions and a location-typed
  service. Minimum SDK remains API 30.
- Validation: focused ORS/place-search and route-monitor tests passed,
  `flutter analyze` reported no issues, Android debug APK build succeeded, and
  `git diff --check` passed.
- No Android device/emulator was attached (`flutter devices` only listed Linux
  and Chrome), so live sensor updates, screen lock continuation, notification
  delivery, and physical vibration remain unverified on hardware.

## 2026-12-08 — Jeepney route selection and route-based monitoring

- Added the existing eight-route Davao GeoJSON as a Flutter asset, with a
  tolerant parser for missing optional properties and invalid features.
- Added a post-endpoint jeepney-route picker with route search, actual-geometry
  proximity filtering, all-route browsing, map previews, landmark hints, and
  explicit listed/reverse direction confirmation. Destinations more than
  500 m from a candidate path are flagged and cannot be selected.
- Added route-segment projection and ordered path extraction for closed loops.
  Selected-route remaining distance, destination alerts, and deviation checks
  now use the directed route section; progress is monotonic, low-accuracy GPS
  readings are ignored for alert decisions, and deviation alerts re-arm only
  after three valid on-route readings.
- Saved routes persist only the selected route section plus route ID, number,
  name, and direction. Active-commute state and completed history retain route
  identifiers, direction, endpoints, and lifecycle status; continuous GPS
  coordinates are not uploaded.
- Added ODbL / Database Contents License and OpenStreetMap attribution and
  described the dataset's inferred-geometry limitations in the app and
  `docs/jeepney-routes.md`. No packages were added.
- Validation: `flutter analyze`, all Flutter tests, Android debug APK build,
  `git diff --check`, and Firestore emulator rule loading passed. Emulator
  validation required JDK 25 because the default JDK 17 is unsupported by the
  installed Firebase CLI.
- Deploy the updated `firestore.rules` before testing active commute records,
  jeepney route saves, or commute history against production Firestore. No
  Android emulator/device is attached, so live GPS, locked-screen behavior,
  notifications, and vibration still need on-device verification.
