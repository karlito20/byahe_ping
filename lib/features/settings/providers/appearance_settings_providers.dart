import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/appearance_settings_repository.dart';

final appearanceSettingsRepositoryProvider =
    Provider<AppearanceSettingsRepository>((ref) {
      return AppearanceSettingsRepository(FirebaseFirestore.instance);
    });

final appearanceThemeModeProvider = StreamProvider.family<ThemeMode, String>((
  ref,
  userId,
) {
  return ref.watch(appearanceSettingsRepositoryProvider).watchThemeMode(userId);
});
