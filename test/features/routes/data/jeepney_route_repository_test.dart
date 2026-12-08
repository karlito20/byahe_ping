import 'package:byahe_ping/features/routes/data/jeepney_route_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  const repository = JeepneyRouteRepository();

  test('parses coordinate order and tolerates missing optional properties', () {
    final routes = repository.parseGeoJson('''
      {
        "type": "FeatureCollection",
        "features": [{
          "type": "Feature",
          "properties": {"id": "test-1", "number": "1"},
          "geometry": {
            "type": "LineString",
            "coordinates": [[121.0, 14.6], [121.01, 14.61]]
          }
        }]
      }
    ''');

    expect(routes, hasLength(1));
    expect(routes.single.points.first, const LatLng(14.6, 121));
    expect(routes.single.name, 'Route test-1');
    expect(routes.single.status, 'status unavailable');
    expect(routes.single.anchors, isEmpty);
    expect(routes.single.returnAnchors, isEmpty);
    expect(routes.single.distanceMeters, isNull);
  });

  test('reads route and return landmarks when present', () {
    final routes = repository.parseGeoJson('''
      {
        "type": "FeatureCollection",
        "features": [{
          "properties": {
            "id": "test-2",
            "number": "2",
            "name": "Test Loop",
            "status": "inferred_from_official_route_structure",
            "distance_km": 4.5,
            "anchors": [{"id": "start", "name": "Start"}],
            "return_anchors": [{"id": "market", "name": "Market"}]
          },
          "geometry": {
            "type": "LineString",
            "coordinates": [[121.0, 14.6], [121.01, 14.61]]
          }
        }]
      }
    ''');

    expect(routes.single.anchors, ['Start']);
    expect(routes.single.returnAnchors, ['Market']);
    expect(routes.single.distanceMeters, 4500);
    expect(routes.single.status, 'inferred_from_official_route_structure');
  });

  test('skips features with missing or invalid LineString geometry', () {
    final routes = repository.parseGeoJson('''
      {
        "type": "FeatureCollection",
        "features": [
          {"properties": {"id": "missing"}, "geometry": null},
          {
            "properties": {"id": "invalid"},
            "geometry": {
              "type": "LineString",
              "coordinates": [[181, 14], [121, 14]]
            }
          }
        ]
      }
    ''');

    expect(routes, isEmpty);
  });

  test('rejects invalid feature collection documents', () {
    expect(
      () => repository.parseGeoJson('{"type":"Feature","features":[]}'),
      throwsFormatException,
    );
  });

  test(
    'loads the bundled Davao dataset without assuming route anchors exist',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final routes = await repository.loadRoutes();

      expect(routes, hasLength(8));
      final route12 = routes.singleWhere((route) => route.id == 'davao-12');
      expect(route12.anchors, isEmpty);
      expect(route12.returnAnchors, isEmpty);
      expect(route12.points, isNotEmpty);
    },
  );
}
