# Byahe Ping

Flutter application for commuter destination alerts and route monitoring.

## Local configuration

Copy `config/local.example.json` to `config/local.json` and put local-only
values there. `config/local.json` is ignored by Git. Pass it to Flutter with:

```sh
flutter run --dart-define-from-file=config/local.json
```

Values supplied this way are compiled into the app; do not treat them as
secrets against someone with access to the built app.

## Firebase

The app uses the Firebase project configured in `android/app/google-services.json`
and `lib/firebase_options.dart`. Firestore rules are maintained in
`firestore.rules`; deploy them with `firebase deploy --only firestore:rules`
after selecting the intended Firebase project in the Firebase CLI.

## Android commute monitoring

The minimum supported Android version is Android 11 (API 30).

Starting a commute asks for location and notification access. Background
monitoring requires the user to allow location all the time in Android app
settings; if that access or device location is off, monitoring will not start.
Geolocator runs the location stream with an Android foreground notification and
wake lock while the commute is active. The app does not automatically restart
monitoring after the user force-stops it.

Route planning requests foreground location permission when opened, centers
the map on a GPS fix when available, and exposes a “Use my location” action to
set the current position as the origin. Place search uses the configured local
OpenRouteService key and restricts results to the Philippines. The map shows a
heading arrow based on GPS course while moving; it is not a compass heading
when stationary.

During a commute, the map follows the live position until the user pans away.
The recenter button restores follow mode. Remaining distance is measured along
the saved route geometry; ETA is estimated using the original ORS route time
and distance, not live traffic.

The manifest declares coarse/fine and background location, location
foreground-service, notifications, and vibration permissions. Background
location is a restricted Android/Google Play permission and should only be
requested for this core feature. The notification plugin currently requires
compile SDK 37 and core-library desugaring; this project keeps its target SDK
at the Flutter default.

Alert thresholds and sound/vibration preferences are saved to the user's
`/settings/alerts` document. Completed commutes are added to that user's
`/commuteHistory` subcollection. Deploy the changed Firestore rules after
adding these features.

The Premium screen is informational only. Its unlock and restore buttons are
intentionally non-functional; this build has no payment flow or entitlement
system.
