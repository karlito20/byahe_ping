import 'package:latlong2/latlong.dart';

class RoutePlan {
  const RoutePlan({
    required this.origin,
    required this.destination,
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final LatLng origin;
  final LatLng destination;
  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
}

class SavedRoute {
  const SavedRoute({required this.id, required this.name, required this.plan});

  final String id;
  final String name;
  final RoutePlan plan;
}
