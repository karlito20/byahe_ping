import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationPermissionException implements Exception {
  const NotificationPermissionException();

  @override
  String toString() => 'Allow notifications to receive commute alerts.';
}

class AlertNotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> ensureReady() async {
    if (!_initialized) {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _initialized = true;
    }

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) {
      throw const NotificationPermissionException();
    }

    if (await android.areNotificationsEnabled() == true) return;
    if (await android.requestNotificationsPermission() != true) {
      throw const NotificationPermissionException();
    }
  }

  Future<void> showDestinationAlert(
    double distanceMeters, {
    required bool soundEnabled,
    required bool vibrationEnabled,
  }) {
    return _show(
      id: 1,
      title: 'Destination nearby',
      body: 'You are ${distanceMeters.round()} m from your destination.',
      soundEnabled: soundEnabled,
      vibrationEnabled: vibrationEnabled,
    );
  }

  Future<void> showRouteDeviationAlert(
    double distanceMeters, {
    required bool soundEnabled,
    required bool vibrationEnabled,
  }) {
    return _show(
      id: 2,
      title: 'Route deviation detected',
      body: 'You are ${distanceMeters.round()} m from your saved route.',
      soundEnabled: soundEnabled,
      vibrationEnabled: vibrationEnabled,
    );
  }

  Future<void> _show({
    required int id,
    required String title,
    required String body,
    required bool soundEnabled,
    required bool vibrationEnabled,
  }) {
    final soundSegment = soundEnabled ? 'sound' : 'silent';
    final vibrationSegment = vibrationEnabled ? 'vibrate' : 'no_vibrate';
    return _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'commute_alerts_${soundSegment}_$vibrationSegment',
          'Commute alerts (${soundEnabled ? 'sound' : 'silent'}, '
              '${vibrationEnabled ? 'vibration' : 'no vibration'})',
          channelDescription:
              'Destination proximity and route deviation alerts.',
          importance: Importance.max,
          priority: Priority.high,
          enableVibration: vibrationEnabled,
          playSound: soundEnabled,
        ),
      ),
    );
  }
}
