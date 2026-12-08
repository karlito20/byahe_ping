import 'package:latlong2/latlong.dart';

class RoutePlan {
  const RoutePlan({
    required this.origin,
    required this.destination,
    required this.points,
    required this.distanceMeters,
    this.viaPoints = const [],
  });

  final LatLng origin;
  final LatLng destination;
  final List<LatLng> points;
  final double distanceMeters;
  final List<LatLng> viaPoints;
}

class SavedRoute {
  const SavedRoute({required this.id, required this.name, required this.plan});

  final String id;
  final String name;
  final RoutePlan plan;
}
