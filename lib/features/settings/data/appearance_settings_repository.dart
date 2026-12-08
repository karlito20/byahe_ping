import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

class AppearanceSettingsRepository {
  AppearanceSettingsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _settingsFor(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('settings')
        .doc('appearance');
  }

  Stream<ThemeMode> watchThemeMode(String userId) {
    return _settingsFor(userId).snapshots().map((document) {
      if (!document.exists) return ThemeMode.system;
      final value = document.data()?['themeMode'];
      return switch (value) {
        'system' => ThemeMode.system,
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => throw const FormatException(
          'Appearance settings contain an invalid theme mode.',
        ),
      };
    });
  }

  Future<void> saveThemeMode(String userId, ThemeMode themeMode) {
    final mode = switch (themeMode) {
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
    };
    return _settingsFor(userId)
        .set({'themeMode': mode, 'updatedAt': FieldValue.serverTimestamp()});
  }
}
