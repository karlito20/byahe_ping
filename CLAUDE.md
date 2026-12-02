# Byahe Ping – Project Instructions

## 1. Project Overview

Byahe Ping is a Flutter-based mobile application designed to help commuters avoid missing their destinations and become aware of unexpected route changes.

The application combines GPS-based location monitoring, destination proximity alerts, and route deviation detection.

The application is primarily intended for Android devices and will initially be developed as an academic project.

## 2. Technology Stack

The following technologies and services will be used:

- Flutter and Dart – Mobile application development.
- Firebase Authentication – User registration and login.
- Cloud Firestore – Cloud database for user information, saved routes, settings, and commute history.
- Flutter Map – Map display using OpenStreetMap-compatible tile sources. Do not use Google Maps SDK.
- OpenRouteService – Route generation and route information.
- GPS / Location Services – Current location and background location monitoring.

Use maintained, compatible Flutter packages. Check the latest stable versions and documentation before installing dependencies.

## 3. Main Application Features

Implement the following functionalities:

1. User authentication and account management.
2. Destination proximity alerts.
3. Route deviation detection and alerts.
4. Live location monitoring.
5. Route selection and route suggestions.
6. Start, pause, resume, and end commute controls.
7. Saved route management.
8. Commute history.
9. Configurable alert settings.
10. Free and premium feature restrictions.
11. Emergency location-sharing functionality for premium users.

### Free and Premium Restrictions

Free users:

- Maximum of three saved recurring routes.
- Standard destination proximity alerts.
- Standard route deviation alerts.
- Default alarm sounds.

Premium users:

- Unlimited saved routes.
- Customizable alarm sounds.
- Emergency location-sharing triggers.

Premium is a one-time unlock, not a recurring subscription.

## 4. Architecture and Code Organization

Use a maintainable, feature-based project structure.

Keep the following concerns separate:

- User interface and reusable widgets.
- Application state management.
- Business logic.
- Models and data handling.
- Firebase services.
- External API services.
- Location monitoring and notification services.

Use a consistent state-management solution. Riverpod is preferred unless there is a strong technical reason to use another solution.

Avoid placing application logic directly inside large widget files.

Create reusable components where appropriate.

## 5. Mapping and Routing

Use Flutter Map for displaying maps.

Use OpenRouteService for route generation and route information.

Use the current API host:
https://api.heigit.org/openrouteservice/

Do not use the deprecated api.openrouteservice.org host.

Do not use Google Maps or Google Maps SDK.

Keep API requests inside a dedicated service rather than implementing them directly inside UI widgets.

Do not hardcode API keys or commit credentials to Git.

Important: OpenRouteService road-routing profiles do not represent actual jeepney or UV Express routes. Do not assume that a suggested driving route is the exact route taken by public transportation. The design should support saved or user-selected reference routes.

## 6. Location Monitoring and Alerts

Location monitoring is one of the most important parts of the application.

The application must support:

- Receiving GPS location updates.
- Monitoring the user's location while the application is in the background.
- Continuing monitoring when the device screen is locked, subject to Android restrictions and permissions.
- Calculating distance to the selected destination.
- Comparing current location against the selected route.
- Configurable destination proximity thresholds.
- Route deviation thresholds and consecutive readings to reduce false alerts.
- Sound and vibration notifications.
- Pause, resume, and end monitoring controls.

Use appropriate Android background location permissions and foreground service configuration where required.

Do not assume background monitoring will survive a force-stop by the user.

Explain any required AndroidManifest.xml changes and native Android configuration.

## 7. Firebase and Data Management

Use Firebase Authentication for account management.

Use Cloud Firestore for:

- User profiles.
- Saved routes.
- Alert configurations.
- Commute history.
- Premium status.

Keep user-specific records associated with the authenticated user's UID.

Implement appropriate Firestore security rules. Users must not be able to access or modify another user's private data.

Never use unrestricted Firestore rules in the final implementation.

## 8. Development Guidelines

Before implementing major features:

1. Inspect the existing project structure.
2. Explain the proposed implementation and package requirements.
3. Identify necessary Android permissions and configuration.
4. Implement features in manageable stages.
5. Test the implementation before proceeding.

Do not install unnecessary packages.

Do not use deprecated APIs or abandoned packages.

Do not arbitrarily change the Flutter SDK version.

Preserve existing working functionality when modifying the application.

Keep the interface simple, consistent, and suitable for mobile devices.

## 9. Testing and Validation

After implementing a feature:

- Run flutter analyze.
- Run relevant Flutter tests.
- Resolve errors before moving to the next feature.
- Test Firebase operations.
- Test API responses and error handling.
- Test location permissions and background monitoring on an Android device.

Document any functionality that cannot be fully tested without physical hardware, API credentials, or external configuration.
