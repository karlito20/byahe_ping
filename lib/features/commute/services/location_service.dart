import 'dart:io';

import 'package:geolocator/geolocator.dart';

class LocationAccessException implements Exception {
  const LocationAccessException(
    this.message, {
    this.openAppSettings = false,
    this.openLocationSettings = false,
  });

  final String message;
  final bool openAppSettings;
  final bool openLocationSettings;

  @override
  String toString() => message;
}

class LocationService {
  Future<void> ensureForegroundLocationAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationAccessException(
        'Device location services must be enabled to retrieve the current position.',
        openLocationSettings: true,
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationAccessException(
        'Location permission is required to retrieve the current position.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationAccessException(
        'Location access is required in app settings.',
        openAppSettings: true,
      );
    }
  }

  Future<void> ensureBackgroundLocationAccess() async {
    if (!Platform.isAndroid) {
      throw const LocationAccessException(
        'Commute monitoring is currently supported on Android only.',
      );
    }

    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationAccessException(
        'Turn on device location to start commute monitoring.',
        openLocationSettings: true,
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const LocationAccessException(
        'Location permission is needed to monitor this commute.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationAccessException(
        'Allow location access in app settings to monitor a commute.',
        openAppSettings: true,
      );
    }
    if (permission != LocationPermission.always) {
      throw const LocationAccessException(
        'Choose “Allow all the time” in app location settings so monitoring '
        'can continue when the screen is locked.',
        openAppSettings: true,
      );
    }
  }

  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  Future<Position> getCurrentPosition() {
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  }

  Stream<Position> foregroundPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 2,
        intervalDuration: const Duration(seconds: 2),
      ),
    );
  }

  Stream<Position> positionStream() {
    if (!Platform.isAndroid) {
      throw const LocationAccessException(
        'Commute monitoring is currently supported on Android only.',
      );
    }

    return Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
        intervalDuration: const Duration(seconds: 5),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Byahe Ping commute active',
          notificationText: 'Location monitoring is active.',
          enableWakeLock: true,
        ),
      ),
    );
  }
}
