import 'package:latlong2/latlong.dart';

class RoutePlan {
  const RoutePlan({
    required this.origin,
    required this.destination,
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    this.jeepneyRouteId,
    this.jeepneyRouteNumber,
    this.jeepneyRouteName,
    this.jeepneyDirection,
  }) : assert(
         jeepneyRouteId == null ||
             (jeepneyRouteNumber != null &&
                 jeepneyRouteName != null &&
                 jeepneyDirection != null),
       ),
       assert(
         jeepneyRouteId != null ||
             (jeepneyRouteNumber == null &&
                 jeepneyRouteName == null &&
                 jeepneyDirection == null),
       );

  final LatLng origin;
  final LatLng destination;
  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
  final String? jeepneyRouteId;
  final String? jeepneyRouteNumber;
  final String? jeepneyRouteName;
  final String? jeepneyDirection;
}

class SavedRoute {
  const SavedRoute({required this.id, required this.name, required this.plan});

  final String id;
  final String name;
  final RoutePlan plan;
}
