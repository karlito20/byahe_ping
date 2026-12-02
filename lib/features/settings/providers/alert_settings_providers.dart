import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alert_settings_repository.dart';
import '../domain/alert_settings.dart';

final alertSettingsRepositoryProvider = Provider<AlertSettingsRepository>((
  ref,
) {
  return AlertSettingsRepository(FirebaseFirestore.instance);
});

final alertSettingsProvider = StreamProvider.family<AlertSettings, String>((
  ref,
  userId,
) {
  return ref.watch(alertSettingsRepositoryProvider).watchSettings(userId);
});
