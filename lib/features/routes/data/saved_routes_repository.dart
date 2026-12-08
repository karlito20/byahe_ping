import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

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
      'viaPoints': plan.viaPoints.map(_coordinateData).toList(growable: false),
      'distanceMeters': plan.distanceMeters,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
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
    final rawViaPoints = data['viaPoints'];
    final distance = data['distanceMeters'];
    if (name is! String ||
        geometry is! List ||
        geometry.length < 2 ||
        (rawViaPoints != null &&
            (rawViaPoints is! List || rawViaPoints.length > 5)) ||
        distance is! num) {
      throw const FormatException('A saved route has invalid data.');
    }
    final viaPoints = rawViaPoints is List
        ? List<LatLng>.unmodifiable(rawViaPoints.map(_readCoordinate))
        : const <LatLng>[];

    return SavedRoute(
      id: document.id,
      name: name,
      plan: RoutePlan(
        origin: _readCoordinate(data['origin']),
        destination: _readCoordinate(data['destination']),
        points: List.unmodifiable(geometry.map(_readCoordinate)),
        distanceMeters: distance.toDouble(),
        viaPoints: viaPoints,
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
