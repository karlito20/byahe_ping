import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/active_commute_repository.dart';
import '../services/alert_notification_service.dart';
import '../services/location_service.dart';

final activeCommuteRepositoryProvider = Provider<ActiveCommuteRepository>((
  ref,
) {
  return ActiveCommuteRepository(FirebaseFirestore.instance);
});

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

final alertNotificationServiceProvider = Provider<AlertNotificationService>((
  ref,
) {
  return AlertNotificationService();
});
