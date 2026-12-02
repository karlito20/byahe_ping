import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../data/open_route_service.dart';
import '../data/saved_routes_repository.dart';
import '../domain/route_plan.dart';
import '../providers/route_providers.dart';

enum _RoutePointTarget { origin, destination }

class RoutePlannerScreen extends ConsumerStatefulWidget {
  const RoutePlannerScreen({
    required this.userId,
    this.initialRoute,
    super.key,
  });

  final String userId;
  final SavedRoute? initialRoute;

  @override
  ConsumerState<RoutePlannerScreen> createState() => _RoutePlannerScreenState();
}

class _RoutePlannerScreenState extends ConsumerState<RoutePlannerScreen> {
  static const _defaultMapCenter = LatLng(14.5995, 120.9842);

  LatLng? _origin;
  LatLng? _destination;
  RoutePlan? _route;
  _RoutePointTarget _target = _RoutePointTarget.origin;
  String? _errorMessage;
  bool _isRouting = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final initialRoute = widget.initialRoute;
    if (initialRoute != null) {
      _origin = initialRoute.plan.origin;
      _destination = initialRoute.plan.destination;
      _route = initialRoute.plan;
      _target = _RoutePointTarget.destination;
    }
  }

  void _selectPoint(LatLng point) {
    setState(() {
      if (_target == _RoutePointTarget.origin) {
        _origin = point;
      } else {
        _destination = point;
      }
      _route = null;
      _errorMessage = null;
    });
  }

  Future<void> _buildRoute() async {
    final origin = _origin;
    final destination = _destination;
    if (origin == null || destination == null) return;

    setState(() {
      _isRouting = true;
      _route = null;
      _errorMessage = null;
    });
    try {
      final route = await ref
          .read(openRouteServiceProvider)
          .getDrivingRoute(origin: origin, destination: destination);
      if (mounted) setState(() => _route = route);
    } on OpenRouteServiceException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isRouting = false);
    }
  }

  Future<void> _saveRoute() async {
    final route = _route;
    if (route == null) return;

    final nameController = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save route'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'Route name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, nameController.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    nameController.dispose();
    if (name == null) return;
    if (name.isEmpty) {
      setState(() => _errorMessage = 'Enter a name for this route.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(savedRoutesRepositoryProvider)
          .saveRoute(userId: widget.userId, name: name, plan: route);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Route saved.')));
      }
    } on SavedRouteLimitException catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage =
              error.message ?? 'The route could not be saved (${error.code}).',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final markers = <Marker>[
      if (_origin case final origin?)
        Marker(
          point: origin,
          width: 44,
          height: 44,
          child: Icon(
            Icons.trip_origin,
            size: 32,
            color: theme.colorScheme.primary,
          ),
        ),
      if (_destination case final destination?)
        Marker(
          point: destination,
          width: 44,
          height: 44,
          child: Icon(
            Icons.location_on,
            size: 40,
            color: theme.colorScheme.error,
          ),
        ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Plan a route')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Select a point, then tap the map. Set both an origin and '
                    'a destination to request a road-route suggestion.',
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<_RoutePointTarget>(
                    segments: const [
                      ButtonSegment(
                        value: _RoutePointTarget.origin,
                        icon: Icon(Icons.trip_origin),
                        label: Text('Set origin'),
                      ),
                      ButtonSegment(
                        value: _RoutePointTarget.destination,
                        icon: Icon(Icons.location_on),
                        label: Text('Set destination'),
                      ),
                    ],
                    selected: {_target},
                    onSelectionChanged: (selection) {
                      setState(() => _target = selection.first);
                    },
                  ),
                  if (_errorMessage case final message?) ...[
                    const SizedBox(height: 8),
                    Text(
                      message,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: _origin ?? _defaultMapCenter,
                  initialZoom: 13,
                  onTap: (_, point) => _selectPoint(point),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.karlito20.byahe_ping',
                  ),
                  if (_route case final route?)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: route.points,
                          strokeWidth: 5,
                          color: theme.colorScheme.primary,
                        ),
                      ],
                    ),
                  if (markers.isNotEmpty) MarkerLayer(markers: markers),
                  const RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution(
                        '© OpenStreetMap contributors — openstreetmap.org/copyright',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _buildRouteActions(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteActions(ThemeData theme) {
    final route = _route;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (route != null) ...[
            Text(
              '${(route.distanceMeters / 1000).toStringAsFixed(1)} km · '
              '${(route.durationSeconds / 60).round()} min driving estimate',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            const Text(
              'This is a road-routing suggestion, not a jeepney or UV Express '
              'route.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isSaving ? null : _saveRoute,
              icon: _isSaving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.bookmark_add_outlined),
              label: const Text('Save route'),
            ),
          ],
          FilledButton.icon(
            onPressed: _isRouting || _origin == null || _destination == null
                ? null
                : _buildRoute,
            icon: _isRouting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.alt_route),
            label: Text(_isRouting ? 'Finding route…' : 'Get road suggestion'),
          ),
        ],
      ),
    );
  }
}
