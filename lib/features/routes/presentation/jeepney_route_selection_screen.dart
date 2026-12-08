import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../data/jeepney_route_repository.dart';
import '../domain/jeepney_route.dart';
import '../domain/jeepney_route_geometry.dart';

class JeepneyRouteSelectionScreen extends StatefulWidget {
  const JeepneyRouteSelectionScreen({
    required this.origin,
    required this.destination,
    this.currentPosition,
    super.key,
  });

  final LatLng origin;
  final LatLng destination;
  final LatLng? currentPosition;

  @override
  State<JeepneyRouteSelectionScreen> createState() =>
      _JeepneyRouteSelectionScreenState();
}

class _JeepneyRouteSelectionScreenState
    extends State<JeepneyRouteSelectionScreen> {
  final _searchController = TextEditingController();
  final _mapController = MapController();
  final _repository = JeepneyRouteRepository();
  late final Future<List<JeepneyRoute>> _routesFuture = _repository
      .loadRoutes();
  JeepneyRoute? _selectedRoute;
  JeepneyRouteDirection? _selectedDirection;
  bool _browseAll = false;
  String _query = '';
  bool _mapReady = false;

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  JeepneyRoutePath _pathFor(
    JeepneyRoute route,
    JeepneyRouteDirection direction,
  ) {
    return JeepneyRouteGeometry.buildPath(
      route: route,
      origin: widget.origin,
      destination: widget.destination,
      direction: direction,
    );
  }

  void _fitToRoute(List<LatLng> points) {
    if (!_mapReady || points.isEmpty) return;
    final bounds = LatLngBounds.fromPoints([
      ...points,
      widget.origin,
      widget.destination,
    ]);
    _mapController.fitCamera(
      CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(28)),
    );
  }

  List<JeepneyRoute> _visibleRoutes(List<JeepneyRoute> routes) {
    final query = _query.trim().toLowerCase();
    final nearbyPosition = widget.currentPosition ?? widget.origin;
    return routes
        .where((route) {
          final distance = JeepneyRouteGeometry.distanceToRouteMeters(
            nearbyPosition,
            route.points,
          );
          final isNearby = distance <= JeepneyRouteGeometry.nearbyRadiusMeters;
          final matchesQuery =
              query.isEmpty ||
              route.number.toLowerCase().contains(query) ||
              route.name.toLowerCase().contains(query) ||
              route.anchors.any((name) => name.toLowerCase().contains(query)) ||
              route.returnAnchors.any(
                (name) => name.toLowerCase().contains(query),
              );
          return (_browseAll || isNearby) && matchesQuery;
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Select jeepney route')),
      body: FutureBuilder<List<JeepneyRoute>>(
        future: _routesFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Could not load jeepney routes: ${snapshot.error}'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final routes = snapshot.data!;
          if (routes.isEmpty) {
            return const Center(
              child: Text('No valid jeepney routes are available.'),
            );
          }
          final visibleRoutes = _visibleRoutes(routes);
          final selected = _selectedRoute;
          final selectedPath = selected == null || _selectedDirection == null
              ? null
              : _pathFor(selected, _selectedDirection!);

          return Column(
            children: [
              Container(
                width: double.infinity,
                color: theme.colorScheme.tertiaryContainer,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: const Text(
                  'Reference paths only: service, detours, and route coverage '
                  'may differ. Most paths are inferred, not officially '
                  'verified. Dataset: lugarph/lugar-ph-routes (ODbL 1.0).',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Start\n${widget.origin.latitude.toStringAsFixed(4)}, '
                        '${widget.origin.longitude.toStringAsFixed(4)}',
                      ),
                    ),
                    const Icon(Icons.arrow_forward, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Destination\n'
                        '${widget.destination.latitude.toStringAsFixed(4)}, '
                        '${widget.destination.longitude.toStringAsFixed(4)}',
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 230,
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: widget.origin,
                    initialZoom: 13,
                    onMapReady: () {
                      _mapReady = true;
                      final route = _selectedRoute;
                      if (route != null) _fitToRoute(route.points);
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.karlito20.byahe_ping',
                    ),
                    PolylineLayer(
                      polylines: [
                        for (final route in routes)
                          Polyline(
                            points: route.points,
                            strokeWidth: route.id == selected?.id ? 4 : 2,
                            color: route.id == selected?.id
                                ? theme.colorScheme.tertiary
                                : _routeColor(route.color)
                                      .withValues(alpha: 0.55),
                          ),
                        if (selectedPath?.isUsable() ?? false)
                          Polyline(
                            points: selectedPath!.points,
                            strokeWidth: 6,
                            color: theme.colorScheme.primary,
                          ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        if (widget.currentPosition case final current?)
                          Marker(
                            point: current,
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.navigation,
                              color: theme.colorScheme.secondary,
                            ),
                          ),
                        Marker(
                          point: widget.origin,
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.my_location,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        Marker(
                          point: widget.destination,
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.location_on,
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                    ),
                    const RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution(
                          '© OpenStreetMap contributors — '
                          'openstreetmap.org/copyright',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'Search route number, name, or landmark',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.clear),
                          ),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _browseAll
                            ? 'Browsing all ${routes.length} dataset routes'
                            : 'Routes within 2 km of your start',
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _browseAll = !_browseAll),
                      child: Text(_browseAll ? 'Nearby only' : 'Browse all'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: visibleRoutes.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            _browseAll
                                ? 'No routes match that search.'
                                : 'No routes found nearby. Search or browse '
                                      'all available dataset routes.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: visibleRoutes.length,
                        itemBuilder: (context, index) {
                          final route = visibleRoutes[index];
                          final nearbyPosition =
                              widget.currentPosition ?? widget.origin;
                          final distance =
                              JeepneyRouteGeometry.distanceToRouteMeters(
                                nearbyPosition,
                                route.points,
                              );
                          return ListTile(
                            selected: route.id == selected?.id,
                            leading: CircleAvatar(
                              backgroundColor: _routeColor(route.color),
                              child: Text(
                                route.number,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            title: Text(route.name),
                            subtitle: Text(
                              '${(distance / 1000).toStringAsFixed(1)} km '
                              'from start · ${_statusLabel(route.status)}'
                              '${route.anchors.isEmpty ? '' : '\nVia ${route.anchors.take(4).join(' · ')}'}',
                            ),
                            isThreeLine: route.anchors.isNotEmpty,
                            onTap: () {
                              setState(() {
                                _selectedRoute = route;
                                _selectedDirection = null;
                              });
                              _fitToRoute(route.points);
                            },
                          );
                        },
                      ),
              ),
              if (selected != null)
                _buildDirectionPicker(context, selected, selectedPath),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDirectionPicker(
    BuildContext context,
    JeepneyRoute route,
    JeepneyRoutePath? selectedPath,
  ) {
    final listed = _pathFor(route, JeepneyRouteDirection.listedGeometry);
    final reversed = _pathFor(route, JeepneyRouteDirection.reverseGeometry);
    final destinationTooFar =
        mathMax(
          listed.destinationSnapDistanceMeters,
          reversed.destinationSnapDistanceMeters,
        ) >
        JeepneyRouteGeometry.maxSnapDistanceMeters;
    final originTooFar =
        mathMax(
          listed.originSnapDistanceMeters,
          reversed.originSnapDistanceMeters,
        ) >
        JeepneyRouteGeometry.maxSnapDistanceMeters;
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 290),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Choose direction for ${route.number} · ${route.name}',
              style: theme.textTheme.titleSmall,
            ),
            if (route.returnAnchors.isNotEmpty)
              Text(
                'Return landmarks: ${route.returnAnchors.take(4).join(' · ')}',
                style: theme.textTheme.bodySmall,
              ),
            if (originTooFar)
              const Text(
                'Your starting point is more than 500 m from this path. '
                'Choose another route or update your starting point.',
              )
            else if (destinationTooFar)
              const Text(
                'Your destination is more than 500 m from this path. This '
                'jeepney route may not serve your destination.',
              )
            else ...[
              RadioGroup<JeepneyRouteDirection>(
                groupValue: _selectedDirection,
                onChanged: (value) {
                  setState(() => _selectedDirection = value);
                  if (value != null) {
                    _fitToRoute(_pathFor(route, value).points);
                  }
                },
                child: Column(
                  children: [
                    for (final direction in JeepneyRouteDirection.values)
                      RadioListTile<JeepneyRouteDirection>(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: direction,
                        title: Text(direction.label),
                        subtitle: Text(
                          '${(_pathFor(route, direction).distanceMeters / 1000).toStringAsFixed(1)} '
                          'km along route',
                        ),
                      ),
                  ],
                ),
              ),
              if (selectedPath != null && !selectedPath.isUsable())
                Text(
                  'The selected direction does not connect your start and '
                  'destination within the 500 m snap tolerance.',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
            ],
            FilledButton.icon(
              onPressed:
                  selectedPath == null ||
                      !selectedPath.isUsable() ||
                      originTooFar ||
                      destinationTooFar
                  ? null
                  : () => Navigator.of(context).pop(
                      JeepneyRouteSelection(route: route, path: selectedPath),
                    ),
              icon: const Icon(Icons.check),
              label: const Text('Use this route'),
            ),
          ],
        ),
      ),
    );
  }

  Color _routeColor(String? value) {
    if (value == null) return Colors.blueGrey;
    final hex = value.replaceFirst('#', '');
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed == null) return Colors.blueGrey;
    return Color(hex.length <= 6 ? parsed | 0xff000000 : parsed);
  }

  String _statusLabel(String status) {
    if (status == 'osm_route_relation') return 'OSM route relation';
    if (status == 'inferred_from_official_route_structure') {
      return 'inferred reference path';
    }
    return status;
  }

  double mathMax(double first, double second) =>
      first > second ? first : second;
}

class JeepneyRouteSelection {
  const JeepneyRouteSelection({required this.route, required this.path});

  final JeepneyRoute route;
  final JeepneyRoutePath path;
}
