import 'package:cloud_firestore/cloud_firestore.dart';

class AccountRepository {
  AccountRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<String?> watchDisplayName(String userId) {
    return _firestore.collection('users').doc(userId).snapshots().map((
      snapshot,
    ) {
      final displayName = snapshot.data()?['displayName'];
      if (displayName != null && displayName is! String) {
        throw const FormatException('The account name has an invalid value.');
      }
      return displayName as String?;
    });
  }

  Future<void> updateDisplayName({
    required String userId,
    required String displayName,
  }) {
    return _firestore.collection('users').doc(userId).update({
      'displayName': displayName,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
