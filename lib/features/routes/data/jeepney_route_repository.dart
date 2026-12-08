import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../domain/jeepney_route.dart';

class JeepneyRouteRepository {
  const JeepneyRouteRepository();

  static const assetPath = 'assets/routes/davao_jeepney_network.geojson';

  Future<List<JeepneyRoute>> loadRoutes() async {
    final geoJson = await rootBundle.loadString(assetPath);
    return parseGeoJson(geoJson);
  }

  List<JeepneyRoute> parseGeoJson(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic> ||
        decoded['type'] != 'FeatureCollection' ||
        decoded['features'] is! List) {
      throw const FormatException('The jeepney route dataset is invalid.');
    }

    final routes = <JeepneyRoute>[];
    for (final feature in decoded['features'] as List) {
      if (feature is! Map<String, dynamic>) continue;
      final properties = feature['properties'];
      final geometry = feature['geometry'];
      if (properties is! Map<String, dynamic> ||
          geometry is! Map<String, dynamic> ||
          geometry['type'] != 'LineString' ||
          geometry['coordinates'] is! List) {
        continue;
      }

      final id = properties['id'];
      final rawCoordinates = geometry['coordinates'] as List;
      if (id is! String || id.trim().isEmpty || rawCoordinates.length < 2) {
        continue;
      }

      final points = <LatLng>[];
      var validGeometry = true;
      for (final coordinate in rawCoordinates) {
        if (coordinate is! List ||
            coordinate.length < 2 ||
            coordinate[0] is! num ||
            coordinate[1] is! num) {
          validGeometry = false;
          break;
        }
        final longitude = (coordinate[0] as num).toDouble();
        final latitude = (coordinate[1] as num).toDouble();
        if (latitude < -90 ||
            latitude > 90 ||
            longitude < -180 ||
            longitude > 180) {
          validGeometry = false;
          break;
        }
        points.add(LatLng(latitude, longitude));
      }
      if (!validGeometry ||
          points.length < 2 ||
          points.skip(1).every((point) => point == points.first)) {
        continue;
      }

      final numberValue = properties['number'];
      final nameValue = properties['name'];
      final distanceValue = properties['distance_km'];
      final distanceMeters = distanceValue is num && distanceValue > 0
          ? distanceValue.toDouble() * 1000
          : null;
      routes.add(
        JeepneyRoute(
          id: id,
          number: numberValue is String && numberValue.trim().isNotEmpty
              ? numberValue
              : id,
          name: nameValue is String && nameValue.trim().isNotEmpty
              ? nameValue
              : 'Route $id',
          status: properties['status'] is String
              ? properties['status'] as String
              : 'status unavailable',
          points: List.unmodifiable(points),
          anchors: _readLandmarks(properties['anchors']),
          returnAnchors: _readLandmarks(properties['return_anchors']),
          color: properties['color'] is String
              ? properties['color'] as String
              : null,
          distanceMeters: distanceMeters,
        ),
      );
    }
    return List.unmodifiable(routes);
  }

  List<String> _readLandmarks(Object? value) {
    if (value is! List) return const [];
    return List.unmodifiable(
      value.map((item) {
        if (item is String) return item;
        if (item is Map<String, dynamic>) {
          final name = item['name'];
          if (name is String && name.trim().isNotEmpty) return name;
          final id = item['id'];
          if (id is String && id.trim().isNotEmpty) return id;
        }
        return null;
      }).whereType<String>(),
    );
  }
}
