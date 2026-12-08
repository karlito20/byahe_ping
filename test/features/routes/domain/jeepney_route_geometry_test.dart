import 'package:byahe_ping/features/routes/domain/jeepney_route.dart';
import 'package:byahe_ping/features/routes/domain/jeepney_route_geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  const route = JeepneyRoute(
    id: 'loop',
    number: '1',
    name: 'Test Loop',
    status: 'inferred',
    points: [
      LatLng(0, 0),
      LatLng(0, 0.01),
      LatLng(0.01, 0.01),
      LatLng(0.01, 0),
      LatLng(0, 0),
    ],
    anchors: ['Start', 'North'],
    returnAnchors: ['South'],
    color: null,
  );

  test('finds distance to the closest route segment, not the first vertex', () {
    final distance = JeepneyRouteGeometry.distanceToRouteMeters(
      const LatLng(0.001, 0.005),
      route.points.take(2).toList(),
    );

    expect(distance, closeTo(111, 3));
  });

  test('projects endpoints and builds ordered route in either direction', () {
    final listed = JeepneyRouteGeometry.buildPath(
      route: route,
      origin: const LatLng(0, 0.002),
      destination: const LatLng(0.002, 0.01),
      direction: JeepneyRouteDirection.listedGeometry,
    );
    final reversed = JeepneyRouteGeometry.buildPath(
      route: route,
      origin: const LatLng(0, 0.002),
      destination: const LatLng(0.002, 0.01),
      direction: JeepneyRouteDirection.reverseGeometry,
    );

    expect(listed.isUsable(), isTrue);
    expect(reversed.isUsable(), isTrue);
    expect(listed.points.first.latitude, closeTo(0, 1e-5));
    expect(listed.points.last.longitude, closeTo(0.01, 1e-5));
    expect(listed.distanceMeters, lessThan(reversed.distanceMeters));
    expect(listed.originSnapDistanceMeters, lessThan(1));
    expect(listed.destinationSnapDistanceMeters, lessThan(1));
  });

  test('uses the entire closed-loop geometry when endpoints coincide', () {
    final path = JeepneyRouteGeometry.buildPath(
      route: route,
      origin: const LatLng(0, 0.002),
      destination: const LatLng(0, 0.002),
      direction: JeepneyRouteDirection.listedGeometry,
    );

    expect(path.distanceMeters, greaterThan(4000));
    expect(path.points.length, greaterThan(route.points.length - 1));
  });

  test('rejects start or destination too far from the reference path', () {
    final path = JeepneyRouteGeometry.buildPath(
      route: route,
      origin: const LatLng(0, 0.002),
      destination: const LatLng(0.03, 0.01),
      direction: JeepneyRouteDirection.listedGeometry,
    );

    expect(path.isUsable(), isFalse);
    expect(path.destinationSnapDistanceMeters, greaterThan(500));
  });
}
