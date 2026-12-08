import 'package:byahe_ping/features/commute/domain/route_monitor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('RouteMonitor', () {
    const route = [LatLng(14.6, 120.98), LatLng(14.6, 121.0)];
    const destination = LatLng(14.6, 121.0);

    test('alerts once when remaining route distance enters the radius', () {
      final monitor = RouteMonitor(
        route: route,
        destination: destination,
        destinationRadiusMeters: 500,
      );

      final first = monitor.update(const LatLng(14.6, 120.996));
      final second = monitor.update(const LatLng(14.6, 120.997));

      expect(first.alerts, hasLength(1));
      expect(first.alerts.single.type, CommuteAlertType.destinationNearby);
      expect(second.alerts, isEmpty);
    });

    test(
      'destination proximity is based on route progress, not straight line',
      () {
        const loop = [
          LatLng(0, 0),
          LatLng(0, 0.02),
          LatLng(0.02, 0.02),
          LatLng(0.02, 0),
          LatLng(0, 0),
        ];
        final monitor = RouteMonitor(
          route: loop,
          destination: const LatLng(0, 0),
          destinationRadiusMeters: 100,
        );

        final update = monitor.update(const LatLng(0.00005, 0.00005));

        expect(update.distanceToDestinationMeters, lessThan(10));
        expect(update.distanceRemainingMeters, greaterThan(1000));
        expect(update.alerts, isEmpty);
      },
    );

    test('requires consecutive accurate readings before deviation alert', () {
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

    test('accounts for GPS accuracy and ignores inaccurate readings', () {
      final monitor = RouteMonitor(
        route: route,
        destination: destination,
        deviationThresholdMeters: 150,
        consecutiveDeviationReadings: 2,
      );
      const offRoutePoint = LatLng(14.603, 120.99);

      expect(
        monitor.update(offRoutePoint, horizontalAccuracyMeters: 150).alerts,
        isEmpty,
      );
      expect(
        monitor.update(offRoutePoint, horizontalAccuracyMeters: 20).alerts,
        isEmpty,
      );
      expect(
        monitor.update(offRoutePoint, horizontalAccuracyMeters: 20).alerts,
        hasLength(1),
      );
      expect(
        monitor.update(offRoutePoint, horizontalAccuracyMeters: 500).alerts,
        isEmpty,
      );
    });

    test('re-arms deviation only after several valid on-route readings', () {
      final monitor = RouteMonitor(
        route: route,
        destination: destination,
        destinationRadiusMeters: 100,
        deviationThresholdMeters: 150,
        consecutiveDeviationReadings: 1,
        deviationResetReadings: 3,
      );
      const onRoutePoint = LatLng(14.6, 120.99);
      const offRoutePoint = LatLng(14.603, 120.99);

      expect(monitor.update(offRoutePoint).alerts, hasLength(1));
      expect(monitor.update(onRoutePoint).alerts, isEmpty);
      expect(monitor.update(offRoutePoint).alerts, isEmpty);
      expect(monitor.update(onRoutePoint).alerts, isEmpty);
      expect(monitor.update(onRoutePoint).alerts, isEmpty);
      expect(monitor.update(onRoutePoint).alerts, isEmpty);
      expect(monitor.update(offRoutePoint).alerts, hasLength(1));
    });

    test('does not move progress backward due to GPS fluctuation', () {
      final monitor = RouteMonitor(
        route: route,
        destination: destination,
        destinationRadiusMeters: 100,
      );

      final advanced = monitor.update(const LatLng(14.6, 120.99));
      final fluctuated = monitor.update(const LatLng(14.6, 120.985));

      expect(
        fluctuated.distanceRemainingMeters,
        closeTo(advanced.distanceRemainingMeters, 0.1),
      );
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
