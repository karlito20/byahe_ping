import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../app/app_widgets.dart';
import '../../commute/presentation/commute_screen.dart';
import '../../commute/services/location_service.dart';
import '../data/open_route_service.dart';
import '../data/saved_routes_repository.dart';
import '../domain/route_plan.dart';
import '../providers/route_providers.dart';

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
  static const _maxRoadPreferences = 5;
  static const _roadPreferenceZoom = 16.0;

  final _mapController = MapController();
  StreamSubscription<Position>? _locationSubscription;
  final List<LatLng> _viaPoints = [];
  Position? _currentPosition;
  LatLng? _origin;
  LatLng? _destination;
  RoutePlan? _route;
  String? _destinationLabel;
  String? _errorMessage;
  bool _isLocating = false;
  bool _isRouting = false;
  bool _isSaving = false;
  bool _mapReady = false;
  bool _showPreview = false;
  double _mapZoom = 13;
  int _routeRequestId = 0;

  @override
  void initState() {
    super.initState();
    final initialRoute = widget.initialRoute;
    if (initialRoute != null) {
      _destination = initialRoute.plan.destination;
      _destinationLabel = initialRoute.name;
      _viaPoints.addAll(initialRoute.plan.viaPoints);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refreshLocation(showErrors: true));
    });
  }

  @override
  void dispose() {
    unawaited(_locationSubscription?.cancel());
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _refreshLocation({bool showErrors = false}) async {
    if (_isLocating) return;
    final keepPreview = _showPreview;
    setState(() {
      _isLocating = true;
      if (showErrors) _errorMessage = null;
    });
    final service = ref.read(routeLocationServiceProvider);
    try {
      await service.ensureForegroundLocationAccess();
      final position = await service.getCurrentPosition();
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() {
        _currentPosition = position;
        _origin = point;
        _isLocating = false;
      });
      if (_mapReady && !_showPreview) _mapController.move(point, 15);

      await _locationSubscription?.cancel();
      _locationSubscription = service.foregroundPositionStream().listen(
        (update) {
          if (!mounted) return;
          setState(() {
            _currentPosition = update;
            if (_destination == null) {
              _origin = LatLng(update.latitude, update.longitude);
            }
          });
        },
        onError: (Object error) {
          if (mounted) {
            setState(
              () => _errorMessage = 'Live location updates stopped: $error',
            );
          }
        },
      );
      if (_destination != null) {
        await _requestRoute(keepPreview: keepPreview);
      }
    } on LocationAccessException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLocating = false;
        if (showErrors) _errorMessage = error.message;
      });
      if (error.openAppSettings) {
        await service.openAppSettings();
      } else if (error.openLocationSettings) {
        await service.openLocationSettings();
      }
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _isLocating = false;
          if (showErrors) {
            _errorMessage = 'Could not get a GPS fix. Check location is enabled and try again.';
          }
        });
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _isLocating = false;
          if (showErrors) _errorMessage = 'Could not get your location: $error';
        });
      }
    }
  }

  void _selectDestination(LatLng destination, String label) {
    setState(() {
      _destination = destination;
      _destinationLabel = label;
      _route = null;
      _viaPoints.clear();
      _showPreview = false;
      _errorMessage = null;
    });
    if (_mapReady) _mapController.move(destination, 15);
    unawaited(_requestRoute().then((_) {}));
  }

  Future<bool> _requestRoute({
    bool keepPreview = false,
    bool keepExistingRoute = false,
  }) async {
    final origin = _origin;
    final destination = _destination;
    if (origin == null || destination == null) return false;

    final requestId = ++_routeRequestId;
    setState(() {
      _isRouting = true;
      _showPreview = keepPreview;
      _errorMessage = null;
    });
    try {
      final route = await ref
          .read(openRouteServiceProvider)
          .getDrivingRoute(
            origin: origin,
            destination: destination,
            viaPoints: List.unmodifiable(_viaPoints),
          );
      if (!mounted || requestId != _routeRequestId) return false;
      setState(() => _route = route);
      if (!keepPreview) _fitRoute(route);
      return true;
    } on OpenRouteServiceException catch (error) {
      if (mounted && requestId == _routeRequestId) {
        setState(() {
          _errorMessage = error.message;
          if (!keepExistingRoute) _route = null;
        });
      }
      return false;
    } finally {
      if (mounted && requestId == _routeRequestId) {
        setState(() => _isRouting = false);
      }
    }
  }

  Future<void> _addRoadPreference(LatLng point) async {
    if (!_showPreview || _route == null || _isRouting) return;
    if (_mapZoom < _roadPreferenceZoom) {
      setState(
        () => _errorMessage =
            'Zoom in to level 16 or higher before selecting a road.',
      );
      return;
    }
    if (_viaPoints.length >= _maxRoadPreferences) {
      setState(
        () => _errorMessage =
            'A maximum of $_maxRoadPreferences road preferences is supported.',
      );
      return;
    }
    if (_viaPoints.any(
      (existing) => const Distance().as(LengthUnit.Meter, point, existing) < 35,
    )) {
      setState(() => _errorMessage = 'A road preference is already nearby.');
      return;
    }

    setState(() {
      _viaPoints.add(point);
      _errorMessage = null;
    });
    final routed = await _requestRoute(
      keepPreview: true,
      keepExistingRoute: true,
    );
    if (!routed && mounted) {
      setState(() => _viaPoints.remove(point));
    }
  }

  Future<void> _removeRoadPreference(int index) async {
    if (_isRouting || index < 0 || index >= _viaPoints.length) return;
    final removed = _viaPoints[index];
    setState(() {
      _viaPoints.removeAt(index);
      _errorMessage = null;
    });
    final routed = await _requestRoute(
      keepPreview: true,
      keepExistingRoute: true,
    );
    if (!routed && mounted) {
      setState(() => _viaPoints.insert(index, removed));
    }
  }

  Future<void> _clearRoadPreferences() async {
    if (_isRouting || _viaPoints.isEmpty) return;
    final previous = List<LatLng>.of(_viaPoints);
    setState(() {
      _viaPoints.clear();
      _errorMessage = null;
    });
    final routed = await _requestRoute(
      keepPreview: true,
      keepExistingRoute: true,
    );
    if (!routed && mounted) {
      setState(() => _viaPoints.addAll(previous));
    }
  }

  void _fitRoute(RoutePlan route) {
    if (!_mapReady) return;
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(route.points),
        padding: const EdgeInsets.all(48),
      ),
    );
  }

  Future<void> _saveRoute() async {
    final route = _route;
    if (route == null) return;

    final nameController = TextEditingController(text: _destinationLabel ?? '');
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

  void _startMonitoring() {
    final route = _route;
    if (route == null) return;
    final savedRoute = SavedRoute(
      id: widget.initialRoute?.id ?? '',
      name: _destinationLabel ?? 'Commute',
      plan: route,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommuteScreen(route: savedRoute, userId: widget.userId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentPosition = _currentPosition;
    final route = _route;
    final markers = <Marker>[
      if (_origin case final origin?)
        Marker(
          point: origin,
          width: 42,
          height: 42,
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
      if (currentPosition case final position?)
        Marker(
          point: LatLng(position.latitude, position.longitude),
          width: 48,
          height: 48,
          child: Icon(
            Icons.navigation,
            size: 30,
            color: theme.colorScheme.primary,
          ),
        ),
      for (var index = 0; index < _viaPoints.length; index++)
        Marker(
          point: _viaPoints[index],
          width: 44,
          height: 44,
          child: Tooltip(
            message: 'Remove road preference ${index + 1}',
            child: GestureDetector(
              onTap: _isRouting ? null : () => _removeRoadPreference(index),
              child: Icon(
                Icons.alt_route_rounded,
                size: 34,
                color: theme.colorScheme.tertiary,
              ),
            ),
          ),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _showPreview ? 'Step 2: Route preview' : 'Step 1: Destination',
        ),
        leading: _showPreview
            ? IconButton(
                tooltip: 'Change destination',
                onPressed: () => setState(() => _showPreview = false),
                icon: const Icon(Icons.arrow_back),
              )
            : null,
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (!_showPreview) _buildDestinationControls(theme),
            if (_showPreview && route != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  children: [
                    Text(
                      _destinationLabel ?? 'Selected destination',
                      style: theme.textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${(route.distanceMeters / 1000).toStringAsFixed(1)} km route distance',
                      style: theme.textTheme.bodyLarge,
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _origin ?? _defaultMapCenter,
                      initialZoom: 13,
                      onMapReady: () {
                        _mapReady = true;
                        if (route != null) {
                          _fitRoute(route);
                        } else if (_origin case final origin?) {
                          _mapController.move(origin, 15);
                        }
                      },
                      onPositionChanged: (camera, _) {
                        _mapZoom = camera.zoom;
                      },
                      onTap: (_, point) {
                        if (_showPreview) {
                          unawaited(_addRoadPreference(point));
                        } else {
                          _selectDestination(point, 'Map destination');
                        }
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.karlito20.byahe_ping',
                      ),
                      if (route case final currentRoute?)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: currentRoute.points,
                              strokeWidth: 5,
                              color: theme.colorScheme.primary,
                            ),
                          ],
                        ),
                      if (markers.isNotEmpty) MarkerLayer(markers: markers),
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
                  Positioned(
                    right: 16,
                    bottom: 16,
                    child: FloatingActionButton.small(
                      heroTag: 'planner_recenter',
                      tooltip: 'Refresh current location',
                      onPressed: _isLocating
                          ? null
                          : () => _refreshLocation(showErrors: true),
                      child: const Icon(Icons.my_location),
                    ),
                  ),
                ],
              ),
            ),
            _buildActions(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildDestinationControls(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: AppPanel(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.touch_app_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _destinationLabel == null
                        ? 'Destination selection'
                        : _destinationLabel!,
                    style: theme.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _isRouting
                        ? 'Calculating route…'
                        : _isLocating
                        ? 'Retrieving current location…'
                        : _destination == null
                        ? 'Select a destination on the map. The current GPS location is used as the origin.'
                        : 'Select another map location to update the destination.',
                    style: theme.textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (_errorMessage case final message?) ...[
                    const SizedBox(height: 4),
                    Text(
                      message,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Refresh current location',
              onPressed: _isLocating
                  ? null
                  : () => _refreshLocation(showErrors: true),
              icon: _isLocating
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActions(ThemeData theme) {
    final route = _route;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_showPreview)
            if (_errorMessage case final message?)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  message,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
          if (route != null)
            AppPanel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.route, color: theme.colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${(route.distanceMeters / 1000).toStringAsFixed(1)} km route',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (!_showPreview)
                    Icon(
                      Icons.check_circle,
                      color: AppColors.success,
                      size: 20,
                    ),
                ],
              ),
            ),
          if (route != null) const SizedBox(height: 10),
          if (route != null && !_showPreview)
            FilledButton.icon(
              onPressed: () => setState(() => _showPreview = true),
              icon: const Icon(Icons.route),
              label: const Text('Continue to route preview'),
            ),
          if (route != null && _showPreview) ...[
            AppPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Road preferences (${_viaPoints.length}/$_maxRoadPreferences)',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'To prefer a road, zoom to level 16 or higher and tap it. OpenRouteService snaps the point to a drivable road within 35 m and routes through it. Add points in travel order; tap a marker to remove it.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (_viaPoints.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: _isRouting ? null : _clearRoadPreferences,
                      child: const Text('Clear road preferences'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _isRouting ? null : _startMonitoring,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start Monitoring'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isSaving || _isRouting ? null : _saveRoute,
              icon: _isSaving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.bookmark_add_outlined),
              label: const Text('Save route'),
            ),
          ],
          if (route == null && !_isRouting && _errorMessage == null)
            Text(
              _origin == null
                  ? 'Retrieving current location…'
                  : 'A destination is required to generate the route.',
              textAlign: TextAlign.center,
            ),
          if (_isRouting) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
