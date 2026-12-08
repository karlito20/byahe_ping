import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../domain/route_plan.dart';

class PlaceSearchResult {
  const PlaceSearchResult({required this.label, required this.location});

  final String label;
  final LatLng location;
}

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
  static const _geocodeUri =
      'https://api.heigit.org/openrouteservice/geocode/search';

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

  Future<List<PlaceSearchResult>> searchPlaces(String query) async {
    if (_apiKey.isEmpty) {
      throw const OpenRouteServiceException(
        'OpenRouteService key is missing. Add ORS_API_KEY to config/local.json '
        'and run with --dart-define-from-file=config/local.json.',
      );
    }

    final trimmedQuery = query.trim();
    if (trimmedQuery.length < 3) {
      throw const OpenRouteServiceException(
        'Enter at least three characters to search.',
      );
    }

    late final http.Response response;
    try {
      response = await _client
          .get(
            Uri.parse(_geocodeUri).replace(
              queryParameters: {
                'text': trimmedQuery,
                'size': '6',
                'boundary.country': 'PH',
              },
            ),
            headers: {'Authorization': _apiKey},
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const OpenRouteServiceException(
        'Place search timed out. Try again.',
      );
    } on http.ClientException {
      throw const OpenRouteServiceException(
        'Could not connect to place search. Check your internet connection.',
      );
    }

    if (response.statusCode != 200) {
      final message = switch (response.statusCode) {
        401 || 403 => 'OpenRouteService rejected the API key.',
        429 => 'OpenRouteService rate limit reached. Try again later.',
        _ => 'Place search returned HTTP ${response.statusCode}.',
      };
      throw OpenRouteServiceException(message);
    }

    try {
      return _parsePlaces(response.body);
    } on FormatException {
      throw const OpenRouteServiceException(
        'Place search returned an invalid response.',
      );
    }
  }

  List<PlaceSearchResult> _parsePlaces(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic> || decoded['features'] is! List) {
      throw const FormatException('Expected GeoJSON features.');
    }

    return (decoded['features'] as List)
        .whereType<Map<String, dynamic>>()
        .map((feature) {
          final geometry = feature['geometry'];
          final properties = feature['properties'];
          if (geometry is! Map<String, dynamic> ||
              properties is! Map<String, dynamic>) {
            throw const FormatException('Invalid place feature.');
          }
          final coordinates = geometry['coordinates'];
          final label = properties['label'];
          if (coordinates is! List ||
              coordinates.length < 2 ||
              coordinates[0] is! num ||
              coordinates[1] is! num ||
              label is! String) {
            throw const FormatException('Invalid place result.');
          }
          return PlaceSearchResult(
            label: label,
            location: LatLng(
              (coordinates[1] as num).toDouble(),
              (coordinates[0] as num).toDouble(),
            ),
          );
        })
        .toList(growable: false);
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
