import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import '../../routes/domain/route_plan.dart';

class ActiveCommuteRepository {
  ActiveCommuteRepository(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _activeCommuteFor(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('activeCommutes')
        .doc('current');
  }

  Future<void> start({
    required String userId,
    required SavedRoute savedRoute,
    required DateTime startedAt,
  }) {
    final plan = savedRoute.plan;
    final data = <String, Object>{
      'routeName': savedRoute.name,
      'startCoordinates': _coordinateData(plan.origin),
      'destinationCoordinates': _coordinateData(plan.destination),
      'startedAt': Timestamp.fromDate(startedAt),
      'commuteStatus': 'active',
    };
    if (savedRoute.id.isNotEmpty) {
      data['routeId'] = savedRoute.id;
      data['savedRouteId'] = savedRoute.id;
    }
    return _activeCommuteFor(userId).set(data);
  }

  Future<void> setStatus({required String userId, required String status}) {
    if (status != 'active' && status != 'paused') {
      throw ArgumentError.value(status, 'status', 'Must be active or paused');
    }
    return _activeCommuteFor(userId).update({'commuteStatus': status});
  }

  Future<void> end(String userId) => _activeCommuteFor(userId).delete();

  Map<String, double> _coordinateData(LatLng point) => {
    'latitude': point.latitude,
    'longitude': point.longitude,
  };
}
