import 'package:latlong2/latlong.dart';

class JeepneyRoute {
  const JeepneyRoute({
    required this.id,
    required this.number,
    required this.name,
    required this.status,
    required this.points,
    required this.anchors,
    required this.returnAnchors,
    required this.color,
    this.distanceMeters,
  });

  final String id;
  final String number;
  final String name;
  final String status;
  final List<LatLng> points;
  final List<String> anchors;
  final List<String> returnAnchors;
  final String? color;
  final double? distanceMeters;
}

enum JeepneyRouteDirection {
  listedGeometry,
  reverseGeometry;

  String get label => switch (this) {
    listedGeometry => 'Listed geometry direction',
    reverseGeometry => 'Reverse geometry direction',
  };
}

class JeepneyRoutePath {
  const JeepneyRoutePath({
    required this.direction,
    required this.points,
    required this.distanceMeters,
    required this.originSnapDistanceMeters,
    required this.destinationSnapDistanceMeters,
  });

  final JeepneyRouteDirection direction;
  final List<LatLng> points;
  final double distanceMeters;
  final double originSnapDistanceMeters;
  final double destinationSnapDistanceMeters;

  bool isUsable({double maxSnapDistanceMeters = 500}) =>
      points.length >= 2 &&
      originSnapDistanceMeters <= maxSnapDistanceMeters &&
      destinationSnapDistanceMeters <= maxSnapDistanceMeters;
}
