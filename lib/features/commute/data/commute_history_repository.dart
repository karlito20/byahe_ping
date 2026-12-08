import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import '../domain/route_monitor.dart';
import '../../routes/domain/route_plan.dart';

class CommuteAlertRecord {
  const CommuteAlertRecord({
    required this.type,
    required this.distanceMeters,
    required this.position,
    required this.occurredAt,
  });

  final CommuteAlertType type;
  final double distanceMeters;
  final LatLng position;
  final DateTime occurredAt;
}

class CommuteHistoryRepository {
  CommuteHistoryRepository(this._firestore);

  static const _batchSize = 450;
  static const _maxGeometryPoints = 3000;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _historyFor(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('commuteHistory');
  }

  CollectionReference<Map<String, dynamic>> _alertsFor(
    String userId,
    String commuteId,
  ) {
    return _historyFor(userId).doc(commuteId).collection('alerts');
  }

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchHistory(
    String userId,
  ) {
    return _historyFor(userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs);
  }

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchAlertEvents(
    String userId,
    String commuteId,
  ) {
    return _alertsFor(
      userId,
      commuteId,
    ).orderBy('occurredAt').snapshots().map((snapshot) => snapshot.docs);
  }

  Future<void> saveCompletedCommute({
    required String userId,
    required String? savedRouteId,
    required String routeName,
    required RoutePlan route,
    required DateTime startedAt,
    required int durationSeconds,
    required int alertCount,
    required double distanceMeters,
    required List<CommuteAlertRecord> alertEvents,
  }) async {
    final data = <String, Object>{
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
      'geometry': _geometryData(route.points),
      'viaPoints': route.viaPoints.map(_coordinateData).toList(growable: false),
    };
    if (savedRouteId case final id?) {
      data['routeId'] = id;
      data['savedRouteId'] = id;
    }
    final historyRef = _historyFor(userId).doc();
    if (alertEvents.isEmpty) {
      await historyRef.set(data);
      return;
    }

    for (var start = 0; start < alertEvents.length; start += _batchSize) {
      final batch = _firestore.batch();
      if (start == 0) batch.set(historyRef, data);
      final end = (start + _batchSize).clamp(0, alertEvents.length);
      for (final event in alertEvents.sublist(start, end)) {
        final eventRef = _alertsFor(userId, historyRef.id).doc();
        batch.set(eventRef, _alertData(event));
      }
      await batch.commit();
    }
  }

  Future<void> deleteHistory({
    required String userId,
    required String commuteId,
  }) async {
    final historyRef = _historyFor(userId).doc(commuteId);
    final alertDocs = await _alertsFor(userId, commuteId).get();
    if (alertDocs.docs.isEmpty) {
      await historyRef.delete();
      return;
    }

    for (var start = 0; start < alertDocs.docs.length; start += _batchSize) {
      final batch = _firestore.batch();
      final end = (start + _batchSize).clamp(0, alertDocs.docs.length);
      for (final alert in alertDocs.docs.sublist(start, end)) {
        batch.delete(alert.reference);
      }
      if (end == alertDocs.docs.length) batch.delete(historyRef);
      await batch.commit();
    }
  }

  Map<String, Object> _alertData(CommuteAlertRecord event) => {
    'type': event.type.name,
    'distanceMeters': event.distanceMeters,
    'coordinates': _coordinateData(event.position),
    'occurredAt': Timestamp.fromDate(event.occurredAt),
  };

  List<Map<String, double>> _geometryData(List<LatLng> points) {
    final selectedPoints = points.length <= _maxGeometryPoints
        ? points
        : List<LatLng>.generate(_maxGeometryPoints, (index) {
            final sourceIndex =
                (index * (points.length - 1) / (_maxGeometryPoints - 1))
                    .round();
            return points[sourceIndex];
          }, growable: false);
    return selectedPoints.map(_coordinateData).toList(growable: false);
  }

  Map<String, double> _coordinateData(LatLng point) => {
    'latitude': point.latitude,
    'longitude': point.longitude,
  };
}
