import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import '../../routes/domain/route_plan.dart';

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
    required String savedRouteId,
    required String routeName,
    required RoutePlan route,
    required DateTime startedAt,
    required int durationSeconds,
    required int alertCount,
    required double distanceMeters,
  }) {
    final data = <String, Object>{
      'routeId': route.jeepneyRouteId ?? savedRouteId,
      'savedRouteId': savedRouteId,
      'routeName': routeName,
      'startedAt': Timestamp.fromDate(startedAt),
      'endedAt': FieldValue.serverTimestamp(),
      'durationSeconds': durationSeconds,
      'alertCount': alertCount,
      'distanceMeters': distanceMeters,
      'createdAt': FieldValue.serverTimestamp(),
      'commuteStatus': 'completed',
      'startCoordinates': _coordinateData(route.origin),
      'destinationCoordinates': _coordinateData(route.destination),
    };
    if (route.jeepneyRouteNumber case final routeNumber?) {
      data['routeNumber'] = routeNumber;
    }
    if (route.jeepneyDirection case final direction?) {
      data['selectedDirection'] = direction;
    }
    return _historyFor(userId).add(data);
  }

  Map<String, double> _coordinateData(LatLng point) => {
    'latitude': point.latitude,
    'longitude': point.longitude,
  };
}
