import 'package:cloud_firestore/cloud_firestore.dart';

class CommuteHistoryRepository {
  CommuteHistoryRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _historyFor(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('commuteHistory');
  }

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchHistory(
    String userId,
  ) {
    return _historyFor(userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs);
  }

  Future<void> saveCompletedCommute({
    required String userId,
    required String routeId,
    required String routeName,
    required DateTime startedAt,
    required int durationSeconds,
    required int alertCount,
    required double distanceMeters,
  }) {
    return _historyFor(userId).add({
      'routeId': routeId,
      'routeName': routeName,
      'startedAt': Timestamp.fromDate(startedAt),
      'endedAt': FieldValue.serverTimestamp(),
      'durationSeconds': durationSeconds,
      'alertCount': alertCount,
      'distanceMeters': distanceMeters,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
