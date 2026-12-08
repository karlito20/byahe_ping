import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'jeepney_route.dart';

class JeepneyRouteGeometry {
  const JeepneyRouteGeometry._();

  static const nearbyRadiusMeters = 2000.0;
  static const maxSnapDistanceMeters = 500.0;
  static const _ambiguousProjectionToleranceMeters = 25.0;
  static const _duplicateProgressToleranceMeters = 2.0;
  static const _earthRadiusMeters = 6371008.8;
  static const _degreesToRadians = math.pi / 180;

  static double distanceToRouteMeters(LatLng position, List<LatLng> points) {
    if (points.isEmpty) return double.infinity;
    if (points.length == 1) {
      return const Distance().as(LengthUnit.Meter, position, points.single);
    }

    var closest = double.infinity;
    for (var index = 0; index < points.length - 1; index++) {
      final projection = _project(position, points[index], points[index + 1]);
      closest = math.min(closest, projection.distanceMeters);
    }
    return closest;
  }

  static JeepneyRoutePath buildPath({
    required JeepneyRoute route,
    required LatLng origin,
    required LatLng destination,
    required JeepneyRouteDirection direction,
  }) {
    final orderedPoints = direction == JeepneyRouteDirection.listedGeometry
        ? route.points
        : route.points.reversed.toList(growable: false);
    final cumulative = <double>[0];
    for (var index = 0; index < orderedPoints.length - 1; index++) {
      final length = const Distance().as(
        LengthUnit.Meter,
        orderedPoints[index],
        orderedPoints[index + 1],
      );
      cumulative.add(cumulative.last + length);
    }

    final originProjections = _nearestProjections(
      origin,
      orderedPoints,
      cumulative,
    );
    final destinationProjections = _nearestProjections(
      destination,
      orderedPoints,
      cumulative,
    );
    final totalLength = cumulative.last;
    _Projection? bestOrigin;
    _Projection? bestDestination;
    var bestDistance = double.infinity;
    for (final originProjection in originProjections) {
      for (final destinationProjection in destinationProjections) {
        var destinationProgress = destinationProjection.progressMeters;
        if (destinationProgress <= originProjection.progressMeters + 1) {
          destinationProgress += totalLength;
        }
        final distance = destinationProgress - originProjection.progressMeters;
        if (distance > 0 && distance < bestDistance) {
          bestDistance = distance;
          bestOrigin = originProjection;
          bestDestination = destinationProjection;
        }
      }
    }
    final start = bestOrigin!;
    final end = bestDestination!;
    final destinationProgress = end.progressMeters <= start.progressMeters + 1
        ? end.progressMeters + totalLength
        : end.progressMeters;

    final path = <LatLng>[start.point];
    for (var lap = 0; lap <= 1; lap++) {
      for (var vertex = 1; vertex < orderedPoints.length; vertex++) {
        final progress = cumulative[vertex] + lap * totalLength;
        if (progress > start.progressMeters + 0.1 &&
            progress < destinationProgress - 0.1) {
          path.add(orderedPoints[vertex]);
        }
      }
    }
    path.add(end.point);

    return JeepneyRoutePath(
      direction: direction,
      points: List.unmodifiable(path),
      distanceMeters: bestDistance,
      originSnapDistanceMeters: start.distanceMeters,
      destinationSnapDistanceMeters: end.distanceMeters,
    );
  }

  static List<_Projection> _nearestProjections(
    LatLng point,
    List<LatLng> points,
    List<double> cumulative,
  ) {
    final projections = <_Projection>[];
    var closestDistance = double.infinity;
    for (var index = 0; index < points.length - 1; index++) {
      final projection = _project(point, points[index], points[index + 1]);
      final segmentLength = cumulative[index + 1] - cumulative[index];
      closestDistance = math.min(closestDistance, projection.distanceMeters);
      projections.add(
        _Projection(
          point: projection.point,
          distanceMeters: projection.distanceMeters,
          progressMeters:
              cumulative[index] + projection.fraction * segmentLength,
        ),
      );
    }
    final closeProjections =
        projections
            .where(
              (projection) =>
                  projection.distanceMeters <=
                  closestDistance + _ambiguousProjectionToleranceMeters,
            )
            .toList()
          ..sort(
            (first, second) =>
                first.progressMeters.compareTo(second.progressMeters),
          );
    final distinctProjections = <_Projection>[];
    for (final projection in closeProjections) {
      if (distinctProjections.isEmpty ||
          projection.progressMeters - distinctProjections.last.progressMeters >
              _duplicateProgressToleranceMeters) {
        distinctProjections.add(projection);
      } else if (projection.distanceMeters <
          distinctProjections.last.distanceMeters) {
        distinctProjections[distinctProjections.length - 1] = projection;
      }
    }
    return distinctProjections;
  }

  static _SegmentProjection _project(LatLng point, LatLng start, LatLng end) {
    final latitudeRadians = point.latitude * _degreesToRadians;
    final startX =
        (start.longitude - point.longitude) *
        _degreesToRadians *
        math.cos(latitudeRadians) *
        _earthRadiusMeters;
    final startY =
        (start.latitude - point.latitude) *
        _degreesToRadians *
        _earthRadiusMeters;
    final endX =
        (end.longitude - point.longitude) *
        _degreesToRadians *
        math.cos(latitudeRadians) *
        _earthRadiusMeters;
    final endY =
        (end.latitude - point.latitude) *
        _degreesToRadians *
        _earthRadiusMeters;
    final deltaX = endX - startX;
    final deltaY = endY - startY;
    final lengthSquared = deltaX * deltaX + deltaY * deltaY;
    final fraction = lengthSquared == 0
        ? 0.0
        : (-(startX * deltaX + startY * deltaY) / lengthSquared)
              .clamp(0.0, 1.0)
              .toDouble();
    final nearestX = startX + fraction * deltaX;
    final nearestY = startY + fraction * deltaY;
    return _SegmentProjection(
      point: LatLng(
        start.latitude + (end.latitude - start.latitude) * fraction,
        start.longitude + (end.longitude - start.longitude) * fraction,
      ),
      fraction: fraction,
      distanceMeters: math.sqrt(nearestX * nearestX + nearestY * nearestY),
    );
  }
}

class _Projection {
  const _Projection({
    required this.point,
    required this.distanceMeters,
    required this.progressMeters,
  });

  final LatLng point;
  final double distanceMeters;
  final double progressMeters;
}

class _SegmentProjection {
  const _SegmentProjection({
    required this.point,
    required this.fraction,
    required this.distanceMeters,
  });

  final LatLng point;
  final double fraction;
  final double distanceMeters;
}
