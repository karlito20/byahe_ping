import 'dart:convert';

import 'package:byahe_ping/features/routes/data/open_route_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('OpenRouteService.getDrivingRoute', () {
    test('posts lon/lat and parses the GeoJSON route', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(
          request.url.toString(),
          'https://api.heigit.org/openrouteservice/'
          'v2/directions/driving-car/geojson',
        );
        expect(request.headers['Authorization'], 'test-key');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['coordinates'], [
          [120.98, 14.6],
          [121.0, 14.62],
        ]);
        return http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'coordinates': [
                    [120.98, 14.6],
                    [120.99, 14.61],
                    [121.0, 14.62],
                  ],
                },
                'properties': {
                  'summary': {'distance': 3200},
                },
              },
            ],
          }),
          200,
        );
      });
      final service = OpenRouteService(client: client, apiKey: 'test-key');

      final route = await service.getDrivingRoute(
        origin: const LatLng(14.6, 120.98),
        destination: const LatLng(14.62, 121.0),
      );

      expect(route.points, const [
        LatLng(14.6, 120.98),
        LatLng(14.61, 120.99),
        LatLng(14.62, 121.0),
      ]);
      expect(route.distanceMeters, 3200);
    });

    test('routes through user-selected road preference points', () async {
      const origin = LatLng(14.6, 120.98);
      const viaPoint = LatLng(14.61, 120.99);
      const destination = LatLng(14.62, 121.0);
      final client = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['coordinates'], [
          [120.98, 14.6],
          [120.99, 14.61],
          [121.0, 14.62],
        ]);
        expect(body['radiuses'], [null, 35.0, null]);
        return http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {
                  'coordinates': [
                    [120.98, 14.6],
                    [120.99, 14.61],
                    [121.0, 14.62],
                  ],
                },
                'properties': {
                  'summary': {'distance': 3200},
                },
              },
            ],
          }),
          200,
        );
      });
      final service = OpenRouteService(client: client, apiKey: 'test-key');

      final route = await service.getDrivingRoute(
        origin: origin,
        destination: destination,
        viaPoints: const [viaPoint],
      );

      expect(route.viaPoints, const [viaPoint]);
    });

    test('fails clearly when the local API key is missing', () async {
      final service = OpenRouteService(
        client: MockClient((_) async => fail('Unexpected HTTP request')),
        apiKey: '',
      );

      await expectLater(
        service.getDrivingRoute(
          origin: const LatLng(14.6, 120.98),
          destination: const LatLng(14.62, 121.0),
        ),
        throwsA(
          isA<OpenRouteServiceException>().having(
            (error) => error.message,
            'message',
            contains('ORS_API_KEY'),
          ),
        ),
      );
    });

    test('translates ORS error statuses into a useful message', () async {
      final service = OpenRouteService(
        client: MockClient((_) async => http.Response('{}', 429)),
        apiKey: 'test-key',
      );

      await expectLater(
        service.getDrivingRoute(
          origin: const LatLng(14.6, 120.98),
          destination: const LatLng(14.62, 121.0),
        ),
        throwsA(
          isA<OpenRouteServiceException>().having(
            (error) => error.message,
            'message',
            contains('rate limit'),
          ),
        ),
      );
    });
  });
}
