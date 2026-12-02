import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/alert_notification_service.dart';
import '../services/location_service.dart';

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

final alertNotificationServiceProvider = Provider<AlertNotificationService>((
  ref,
) {
  return AlertNotificationService();
});
