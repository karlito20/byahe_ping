import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../domain/route_plan.dart';

class OpenRouteServiceException implements Exception {
  const OpenRouteServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OpenRouteService {
  OpenRouteService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _apiKey = apiKey ?? const String.fromEnvironment('ORS_API_KEY');

  static const _directionsUri =
      'https://api.heigit.org/openrouteservice/v2/directions/driving-car/geojson';

  final http.Client _client;
  final String _apiKey;

  Future<RoutePlan> getDrivingRoute({
    required LatLng origin,
    required LatLng destination,
  }) async {
    if (_apiKey.isEmpty) {
      throw const OpenRouteServiceException(
        'OpenRouteService key is missing. Add ORS_API_KEY to config/local.json '
        'and run with --dart-define-from-file=config/local.json.',
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse(_directionsUri),
            headers: {
              'Authorization': _apiKey,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'coordinates': [
                [origin.longitude, origin.latitude],
                [destination.longitude, destination.latitude],
              ],
            }),
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const OpenRouteServiceException(
        'The routing request timed out. Try again.',
      );
    } on http.ClientException {
      throw const OpenRouteServiceException(
        'Could not connect to OpenRouteService. Check your internet connection.',
      );
    }

    if (response.statusCode != 200) {
      final message = switch (response.statusCode) {
        401 || 403 => 'OpenRouteService rejected the API key.',
        429 => 'OpenRouteService rate limit reached. Try again later.',
        _ => 'OpenRouteService returned HTTP ${response.statusCode}.',
      };
      throw OpenRouteServiceException(message);
    }

    try {
      return _parseRoute(response.body, origin, destination);
    } on FormatException {
      throw const OpenRouteServiceException(
        'OpenRouteService returned an invalid route response.',
      );
    }
  }

  RoutePlan _parseRoute(String body, LatLng origin, LatLng destination) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a GeoJSON object.');
    }
    final features = decoded['features'];
    if (features is! List || features.isEmpty) {
      throw const FormatException('No route was returned.');
    }
    final feature = features.first;
    if (feature is! Map<String, dynamic>) {
      throw const FormatException('Invalid route feature.');
    }
    final geometry = feature['geometry'];
    final properties = feature['properties'];
    if (geometry is! Map<String, dynamic> ||
        properties is! Map<String, dynamic>) {
      throw const FormatException('Route data is incomplete.');
    }

    final coordinates = geometry['coordinates'];
    final summary = properties['summary'];
    if (coordinates is! List ||
        coordinates.length < 2 ||
        summary is! Map<String, dynamic>) {
      throw const FormatException('Route geometry or summary is missing.');
    }

    final points = <LatLng>[];
    for (final coordinate in coordinates) {
      if (coordinate is! List ||
          coordinate.length < 2 ||
          coordinate[0] is! num ||
          coordinate[1] is! num) {
        throw const FormatException('Invalid route coordinate.');
      }
      points.add(
        LatLng(
          (coordinate[1] as num).toDouble(),
          (coordinate[0] as num).toDouble(),
        ),
      );
    }

    final distance = summary['distance'];
    final duration = summary['duration'];
    if (distance is! num || duration is! num) {
      throw const FormatException('Route distance or duration is missing.');
    }

    return RoutePlan(
      origin: origin,
      destination: destination,
      points: List.unmodifiable(points),
      distanceMeters: distance.toDouble(),
      durationSeconds: duration.toDouble(),
    );
  }
}
