import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import '../domain/jeepney_route.dart';
import '../domain/route_plan.dart';

class SavedRouteLimitException implements Exception {
  const SavedRouteLimitException();

  @override
  String toString() => 'You can save up to three routes.';
}

class SavedRoutesRepository {
  SavedRoutesRepository(this._firestore);

  static const maxSavedRoutes = 3;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _routesFor(String userId) {
    return _firestore.collection('users').doc(userId).collection('savedRoutes');
  }

  Stream<List<SavedRoute>> watchRoutes(String userId) {
    return _routesFor(userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((document) => _savedRouteFromDocument(document))
              .toList(growable: false),
        );
  }

  Future<void> saveRoute({
    required String userId,
    required String name,
    required RoutePlan plan,
  }) async {
    final collection = _routesFor(userId);
    final savedRoutes = await collection.limit(maxSavedRoutes).get();
    if (savedRoutes.size >= maxSavedRoutes) {
      throw const SavedRouteLimitException();
    }

    final data = <String, Object>{
      'name': name,
      'origin': _coordinateData(plan.origin),
      'destination': _coordinateData(plan.destination),
      'geometry': plan.points.map(_coordinateData).toList(growable: false),
      'distanceMeters': plan.distanceMeters,
      'durationSeconds': plan.durationSeconds,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (plan.jeepneyRouteId case final routeId?) {
      data.addAll({
        'jeepneyRouteId': routeId,
        'jeepneyRouteNumber': plan.jeepneyRouteNumber!,
        'jeepneyRouteName': plan.jeepneyRouteName!,
        'jeepneyDirection': plan.jeepneyDirection!,
      });
    }
    await collection.add(data);
  }

  Future<void> deleteRoute({required String userId, required String routeId}) {
    return _routesFor(userId).doc(routeId).delete();
  }

  Map<String, double> _coordinateData(LatLng point) => {
    'latitude': point.latitude,
    'longitude': point.longitude,
  };

  SavedRoute _savedRouteFromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final name = data['name'];
    final geometry = data['geometry'];
    final distance = data['distanceMeters'];
    final duration = data['durationSeconds'];
    final jeepneyRouteId = data['jeepneyRouteId'];
    final jeepneyRouteNumber = data['jeepneyRouteNumber'];
    final jeepneyRouteName = data['jeepneyRouteName'];
    final jeepneyDirection = data['jeepneyDirection'];
    final hasJeepneyMetadata = data.keys.any(
      (key) => key.startsWith('jeepney'),
    );
    if (name is! String ||
        geometry is! List ||
        geometry.length < 2 ||
        distance is! num ||
        duration is! num ||
        (hasJeepneyMetadata &&
            (jeepneyRouteId is! String ||
                jeepneyRouteNumber is! String ||
                jeepneyRouteName is! String ||
                jeepneyDirection is! String ||
                !JeepneyRouteDirection.values.any(
                  (direction) => direction.name == jeepneyDirection,
                )))) {
      throw const FormatException('A saved route has invalid data.');
    }

    return SavedRoute(
      id: document.id,
      name: name,
      plan: RoutePlan(
        origin: _readCoordinate(data['origin']),
        destination: _readCoordinate(data['destination']),
        points: List.unmodifiable(geometry.map(_readCoordinate)),
        distanceMeters: distance.toDouble(),
        durationSeconds: duration.toDouble(),
        jeepneyRouteId: jeepneyRouteId as String?,
        jeepneyRouteNumber: jeepneyRouteNumber as String?,
        jeepneyRouteName: jeepneyRouteName as String?,
        jeepneyDirection: jeepneyDirection as String?,
      ),
    );
  }

  LatLng _readCoordinate(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('A saved route coordinate is invalid.');
    }
    final latitude = value['latitude'];
    final longitude = value['longitude'];
    if (latitude is! num || longitude is! num) {
      throw const FormatException('A saved route coordinate is invalid.');
    }
    return LatLng(latitude.toDouble(), longitude.toDouble());
  }
}
