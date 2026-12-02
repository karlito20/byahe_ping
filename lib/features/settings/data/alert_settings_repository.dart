import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/alert_settings.dart';

class AlertSettingsRepository {
  AlertSettingsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _settingsDocument(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('settings')
        .doc('alerts');
  }

  Stream<AlertSettings> watchSettings(String userId) {
    return _settingsDocument(userId).snapshots().map((snapshot) {
      final data = snapshot.data();
      return data == null ? const AlertSettings() : AlertSettings.fromMap(data);
    });
  }

  Future<void> saveSettings(String userId, AlertSettings settings) {
    return _settingsDocument(userId)
        .set({...settings.toMap(), 'updatedAt': FieldValue.serverTimestamp()});
  }
}
