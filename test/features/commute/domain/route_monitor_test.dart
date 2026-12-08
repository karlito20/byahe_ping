import 'package:byahe_ping/features/commute/domain/route_monitor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('RouteMonitor', () {
    const route = [LatLng(14.6, 120.98), LatLng(14.6, 121.0)];
    const destination = LatLng(14.6, 121.0);

    test('alerts once when the destination enters the proximity radius', () {
      final monitor = RouteMonitor(
        route: route,
        destination: destination,
        destinationRadiusMeters: 500,
      );

      final first = monitor.update(const LatLng(14.6, 120.996));
      final second = monitor.update(const LatLng(14.6, 120.996));

      expect(first.alerts, hasLength(1));
      expect(first.alerts.single.type, CommuteAlertType.destinationNearby);
      expect(second.alerts, isEmpty);
    });

    test('requires consecutive readings before alerting on deviation', () {
      final monitor = RouteMonitor(
        route: route,
        destination: destination,
        destinationRadiusMeters: 100,
        deviationThresholdMeters: 150,
        consecutiveDeviationReadings: 3,
      );
      const offRoutePoint = LatLng(14.603, 120.99);

      expect(monitor.update(offRoutePoint).alerts, isEmpty);
      expect(monitor.update(offRoutePoint).alerts, isEmpty);
      final third = monitor.update(offRoutePoint);

      expect(third.alerts, hasLength(1));
      expect(third.alerts.single.type, CommuteAlertType.routeDeviation);
      expect(third.distanceToRouteMeters, greaterThan(150));
    });

    test('re-arms route deviation alert after returning to the route', () {
      final monitor = RouteMonitor(
        route: route,
        destination: destination,
        destinationRadiusMeters: 100,
        deviationThresholdMeters: 150,
        consecutiveDeviationReadings: 1,
      );
      const onRoutePoint = LatLng(14.6, 120.99);
      const offRoutePoint = LatLng(14.603, 120.99);

      expect(monitor.update(offRoutePoint).alerts, hasLength(1));
      expect(monitor.update(onRoutePoint).alerts, isEmpty);
      expect(monitor.update(offRoutePoint).alerts, hasLength(1));
    });

    test('calculates remaining route distance and estimated time', () {
      final monitor = RouteMonitor(
        route: route,
        destination: destination,
        routeDistanceMeters: 2000,
        routeDurationSeconds: 1200,
        destinationRadiusMeters: 100,
        deviationThresholdMeters: 150,
        consecutiveDeviationReadings: 3,
      );

      final update = monitor.update(const LatLng(14.6, 120.99));

      expect(update.distanceRemainingMeters, closeTo(1078, 80));
      expect(update.estimatedSecondsRemaining, closeTo(647, 50));
    });
  });
}
