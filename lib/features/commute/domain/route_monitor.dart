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
    this.maxLocationAccuracyMeters = 100,
    this.deviationResetReadings = 3,
  }) : _route = List.unmodifiable(route) {
    if (_route.length < 2) {
      throw ArgumentError.value(route.length, 'route.length', 'Must be >= 2');
    }
    if (destinationRadiusMeters <= 0 ||
        deviationThresholdMeters <= 0 ||
        consecutiveDeviationReadings < 1 ||
        maxLocationAccuracyMeters <= 0 ||
        deviationResetReadings < 1) {
      throw ArgumentError('Route monitoring thresholds must be positive.');
    }
    _cumulativeMeters = [0];
    for (var index = 0; index < _route.length - 1; index++) {
      _cumulativeMeters.add(
        _cumulativeMeters.last +
            const Distance().as(
              LengthUnit.Meter,
              _route[index],
              _route[index + 1],
            ),
      );
    }
  }

  static const _earthRadiusMeters = 6371008.8;
  static const _degreesToRadians = math.pi / 180;
  static const _projectionAmbiguityMeters = 30.0;

  final List<LatLng> _route;
  late final List<double> _cumulativeMeters;
  final LatLng destination;
  final double routeDistanceMeters;
  final double routeDurationSeconds;
  final double destinationRadiusMeters;
  final double deviationThresholdMeters;
  final int consecutiveDeviationReadings;
  final double maxLocationAccuracyMeters;
  final int deviationResetReadings;

  bool _destinationAlerted = false;
  bool _deviationAlerted = false;
  int _consecutiveDeviationCount = 0;
  int _consecutiveOnRouteCount = 0;
  double _progressMeters = 0;

  RouteMonitorUpdate update(
    LatLng position, {
    double horizontalAccuracyMeters = 0,
  }) {
    final accurateReading =
        horizontalAccuracyMeters.isFinite &&
        horizontalAccuracyMeters >= 0 &&
        horizontalAccuracyMeters <= maxLocationAccuracyMeters;
    final minimumProgress = math
        .max(0, _progressMeters - _projectionAmbiguityMeters)
        .toDouble();
    final projection = _projectOntoRemainingRoute(
      position,
      minimumProgress: minimumProgress,
      maxProgress: _cumulativeMeters.last,
    );
    final nextProgress = accurateReading
        ? math.max(_progressMeters, projection.progressMeters).toDouble()
        : _progressMeters;
    if (accurateReading) {
      _progressMeters = nextProgress;
    }
    final distanceRemaining = math
        .max(0, _cumulativeMeters.last - nextProgress)
        .toDouble();
    final effectiveRouteDistance = math.max(
      0,
      projection.distanceMeters -
          (horizontalAccuracyMeters.isFinite
              ? horizontalAccuracyMeters
              : maxLocationAccuracyMeters),
    );
    final alerts = <CommuteAlert>[];

    if (accurateReading && distanceRemaining <= destinationRadiusMeters) {
      if (!_destinationAlerted) {
        alerts.add(
          CommuteAlert(
            type: CommuteAlertType.destinationNearby,
            distanceMeters: distanceRemaining,
          ),
        );
        _destinationAlerted = true;
      }
    }

    if (!accurateReading) {
      _consecutiveDeviationCount = 0;
      _consecutiveOnRouteCount = 0;
    } else if (effectiveRouteDistance > deviationThresholdMeters) {
      _consecutiveOnRouteCount = 0;
      _consecutiveDeviationCount++;
      if (_consecutiveDeviationCount >= consecutiveDeviationReadings &&
          !_deviationAlerted) {
        alerts.add(
          CommuteAlert(
            type: CommuteAlertType.routeDeviation,
            distanceMeters: projection.distanceMeters,
          ),
        );
        _deviationAlerted = true;
      }
    } else {
      _consecutiveDeviationCount = 0;
      if (_deviationAlerted) {
        _consecutiveOnRouteCount++;
        if (_consecutiveOnRouteCount >= deviationResetReadings) {
          _deviationAlerted = false;
          _consecutiveOnRouteCount = 0;
        }
      }
    }

    return RouteMonitorUpdate(
      distanceToDestinationMeters: const Distance().as(
        LengthUnit.Meter,
        position,
        destination,
      ),
      distanceToRouteMeters: projection.distanceMeters,
      distanceRemainingMeters: distanceRemaining,
      estimatedSecondsRemaining: routeDistanceMeters <= 0
          ? 0
          : routeDurationSeconds * distanceRemaining / routeDistanceMeters,
      alerts: List.unmodifiable(alerts),
    );
  }

  _RouteProjection _projectOntoRemainingRoute(
    LatLng position, {
    required double minimumProgress,
    required double maxProgress,
  }) {
    final candidates = <_RouteProjection>[];
    final latitudeRadians = position.latitude * _degreesToRadians;
    for (var index = 0; index < _route.length - 1; index++) {
      final segmentStart = _cumulativeMeters[index];
      final segmentEnd = _cumulativeMeters[index + 1];
      if (segmentEnd < minimumProgress || segmentStart > maxProgress) continue;

      final start = _projectCoordinates(
        _route[index],
        position,
        latitudeRadians,
      );
      final end = _projectCoordinates(
        _route[index + 1],
        position,
        latitudeRadians,
      );
      final deltaX = end.x - start.x;
      final deltaY = end.y - start.y;
      final lengthSquared = deltaX * deltaX + deltaY * deltaY;
      final minFraction = segmentEnd == segmentStart
          ? 0.0
          : ((minimumProgress - segmentStart) / (segmentEnd - segmentStart))
                .clamp(0.0, 1.0)
                .toDouble();
      final maxFraction = segmentEnd == segmentStart
          ? 1.0
          : ((maxProgress - segmentStart) / (segmentEnd - segmentStart))
                .clamp(0.0, 1.0)
                .toDouble();
      final fraction = lengthSquared == 0
          ? minFraction
          : (-(start.x * deltaX + start.y * deltaY) / lengthSquared)
                .clamp(minFraction, maxFraction)
                .toDouble();
      final nearestX = start.x + fraction * deltaX;
      final nearestY = start.y + fraction * deltaY;
      final progress = segmentStart + fraction * (segmentEnd - segmentStart);
      candidates.add(
        _RouteProjection(
          distanceMeters: math.sqrt(nearestX * nearestX + nearestY * nearestY),
          progressMeters: progress,
        ),
      );
    }

    if (candidates.isEmpty) {
      return _RouteProjection(
        distanceMeters: double.infinity,
        progressMeters: _progressMeters,
      );
    }
    candidates.sort(
      (first, second) => first.distanceMeters.compareTo(second.distanceMeters),
    );
    final closestDistance = candidates.first.distanceMeters;
    final plausibleCandidates =
        candidates
            .where(
              (candidate) =>
                  candidate.distanceMeters <=
                  closestDistance + _projectionAmbiguityMeters,
            )
            .toList()
          ..sort(
            (first, second) =>
                first.progressMeters.compareTo(second.progressMeters),
          );
    return plausibleCandidates.first;
  }

  _ProjectedCoordinates _projectCoordinates(
    LatLng point,
    LatLng origin,
    double latitudeRadians,
  ) {
    return _ProjectedCoordinates(
      x:
          (point.longitude - origin.longitude) *
          _degreesToRadians *
          math.cos(latitudeRadians) *
          _earthRadiusMeters,
      y:
          (point.latitude - origin.latitude) *
          _degreesToRadians *
          _earthRadiusMeters,
    );
  }
}

class _RouteProjection {
  const _RouteProjection({
    required this.distanceMeters,
    required this.progressMeters,
  });

  final double distanceMeters;
  final double progressMeters;
}

class _ProjectedCoordinates {
  const _ProjectedCoordinates({required this.x, required this.y});

  final double x;
  final double y;
}
