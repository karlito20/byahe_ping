import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

enum CommuteAlertType { destinationNearby, routeDeviation }

class CommuteAlert {
  const CommuteAlert({required this.type, required this.distanceMeters});

  final CommuteAlertType type;
  final double distanceMeters;
}

class RouteMonitorUpdate {
  const RouteMonitorUpdate({
    required this.distanceToDestinationMeters,
    required this.distanceToRouteMeters,
    required this.distanceRemainingMeters,
    required this.estimatedSecondsRemaining,
    required this.alerts,
  });

  final double distanceToDestinationMeters;
  final double distanceToRouteMeters;
  final double distanceRemainingMeters;
  final double estimatedSecondsRemaining;
  final List<CommuteAlert> alerts;
}

class RouteMonitor {
  RouteMonitor({
    required List<LatLng> route,
    required this.destination,
    this.routeDistanceMeters = 0,
    this.routeDurationSeconds = 0,
    this.destinationRadiusMeters = 500,
    this.deviationThresholdMeters = 150,
    this.consecutiveDeviationReadings = 3,
  }) : _route = List.unmodifiable(route) {
    if (_route.length < 2) {
      throw ArgumentError.value(route.length, 'route.length', 'Must be >= 2');
    }
    if (destinationRadiusMeters <= 0 ||
        deviationThresholdMeters <= 0 ||
        consecutiveDeviationReadings < 1) {
      throw ArgumentError('Route monitoring thresholds must be positive.');
    }
  }

  static const _earthRadiusMeters = 6371008.8;
  static const _degreesToRadians = math.pi / 180;

  final List<LatLng> _route;
  final LatLng destination;
  final double routeDistanceMeters;
  final double routeDurationSeconds;
  final double destinationRadiusMeters;
  final double deviationThresholdMeters;
  final int consecutiveDeviationReadings;

  bool _destinationAlerted = false;
  bool _deviationAlerted = false;
  int _consecutiveDeviationCount = 0;

  RouteMonitorUpdate update(LatLng position) {
    final distanceToDestination = const Distance().as(
      LengthUnit.Meter,
      position,
      destination,
    );
    final projection = _projectOntoRoute(position);
    final distanceToRoute = projection.distanceMeters;
    final alerts = <CommuteAlert>[];

    if (distanceToDestination <= destinationRadiusMeters) {
      if (!_destinationAlerted) {
        alerts.add(
          CommuteAlert(
            type: CommuteAlertType.destinationNearby,
            distanceMeters: distanceToDestination,
          ),
        );
        _destinationAlerted = true;
      }
    } else {
      _destinationAlerted = false;
    }

    if (distanceToRoute > deviationThresholdMeters) {
      _consecutiveDeviationCount++;
      if (_consecutiveDeviationCount >= consecutiveDeviationReadings &&
          !_deviationAlerted) {
        alerts.add(
          CommuteAlert(
            type: CommuteAlertType.routeDeviation,
            distanceMeters: distanceToRoute,
          ),
        );
        _deviationAlerted = true;
      }
    } else {
      _consecutiveDeviationCount = 0;
      _deviationAlerted = false;
    }

    return RouteMonitorUpdate(
      distanceToDestinationMeters: distanceToDestination,
      distanceToRouteMeters: distanceToRoute,
      distanceRemainingMeters: projection.distanceRemainingMeters,
      estimatedSecondsRemaining: routeDistanceMeters <= 0
          ? 0
          : routeDurationSeconds *
                projection.distanceRemainingMeters /
                routeDistanceMeters,
      alerts: List.unmodifiable(alerts),
    );
  }

  ({double distanceMeters, double distanceRemainingMeters}) _projectOntoRoute(
    LatLng position,
  ) {
    final latitudeRadians = position.latitude * _degreesToRadians;
    final routePoints = _route
        .map((point) {
          final x =
              (point.longitude - position.longitude) *
              _degreesToRadians *
              math.cos(latitudeRadians) *
              _earthRadiusMeters;
          final y =
              (point.latitude - position.latitude) *
              _degreesToRadians *
              _earthRadiusMeters;
          return (x: x, y: y);
        })
        .toList(growable: false);

    var closestDistance = double.infinity;
    var distanceRemaining = 0.0;
    var bestRemaining = 0.0;
    for (var index = 0; index < routePoints.length - 1; index++) {
      final start = routePoints[index];
      final end = routePoints[index + 1];
      final deltaX = end.x - start.x;
      final deltaY = end.y - start.y;
      final lengthSquared = deltaX * deltaX + deltaY * deltaY;
      final projection = lengthSquared == 0
          ? 0.0
          : (-(start.x * deltaX + start.y * deltaY) / lengthSquared)
                .clamp(0.0, 1.0)
                .toDouble();
      final nearestX = start.x + projection * deltaX;
      final nearestY = start.y + projection * deltaY;
      final distance = math.sqrt(nearestX * nearestX + nearestY * nearestY);
      final segmentLength = math.sqrt(lengthSquared);
      distanceRemaining += segmentLength;
      if (distance < closestDistance) {
        closestDistance = distance;
        bestRemaining =
            segmentLength * (1 - projection) +
            distanceRemaining -
            segmentLength;
      }
    }
    return (
      distanceMeters: closestDistance,
      distanceRemainingMeters: bestRemaining,
    );
  }
}
