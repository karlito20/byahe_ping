import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../commute/services/location_service.dart';
import '../data/open_route_service.dart';
import '../data/saved_routes_repository.dart';
import '../domain/jeepney_route.dart';
import '../domain/route_plan.dart';
import '../providers/route_providers.dart';
import 'jeepney_route_selection_screen.dart';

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

  final _mapController = MapController();
  final _searchController = TextEditingController();
  StreamSubscription<Position>? _locationSubscription;
  Position? _currentPosition;
  LatLng? _origin;
  LatLng? _destination;
  RoutePlan? _route;
  List<PlaceSearchResult> _searchResults = const [];
  _RoutePointTarget _target = _RoutePointTarget.origin;
  String? _errorMessage;
  bool _isLocating = false;
  bool _isSearching = false;
  bool _mapReady = false;
  bool _followUser = true;
  bool _isRouting = false;
  bool _isSelectingJeepneyRoute = false;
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _locateUser(selectAsOrigin: false);
    });
  }

  @override
  void dispose() {
    unawaited(_locationSubscription?.cancel());
    _mapController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _selectPoint(LatLng point) {
    setState(() {
      _followUser = false;
      if (_target == _RoutePointTarget.origin) {
        _origin = point;
      } else {
        _destination = point;
      }
      _route = null;
      _isSelectingJeepneyRoute = false;
      _errorMessage = null;
      _searchResults = const [];
    });
  }

  Future<void> _locateUser({
    required bool selectAsOrigin,
    bool showErrors = true,
  }) async {
    if (_isLocating) return;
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
        _followUser = true;
        _isLocating = false;
        if (selectAsOrigin) {
          _origin = point;
          _target = _RoutePointTarget.destination;
          _route = null;
          _searchResults = const [];
        }
      });
      if (_mapReady) _mapController.move(point, 15);

      await _locationSubscription?.cancel();
      _locationSubscription = service.foregroundPositionStream().listen(
        (update) {
          if (!mounted) return;
          final location = LatLng(update.latitude, update.longitude);
          setState(() => _currentPosition = update);
          if (_followUser && _mapReady) _mapController.move(location, 15);
        },
        onError: (Object error) {
          if (!mounted) return;
          setState(
            () => _errorMessage = 'Live location updates stopped: $error',
          );
        },
      );
    } on LocationAccessException catch (error) {
      if (mounted) {
        setState(() {
          _isLocating = false;
          if (showErrors) _errorMessage = error.message;
        });
        if (error.openAppSettings) {
          await service.openAppSettings();
        } else if (error.openLocationSettings) {
          await service.openLocationSettings();
        }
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

  Future<void> _searchPlaces() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _isSearching = true;
      _errorMessage = null;
      _searchResults = const [];
    });
    try {
      final results = await ref
          .read(openRouteServiceProvider)
          .searchPlaces(_searchController.text);
      if (mounted) {
        setState(() {
          _searchResults = results;
          _isSearching = false;
          if (results.isEmpty) _errorMessage = 'No matching places found.';
        });
      }
    } on OpenRouteServiceException catch (error) {
      if (mounted) {
        setState(() {
          _isSearching = false;
          _errorMessage = error.message;
        });
      }
    }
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

  Future<void> _selectJeepneyRoute() async {
    final origin = _origin;
    final destination = _destination;
    if (origin == null || destination == null || _isSelectingJeepneyRoute) {
      return;
    }

    setState(() {
      _isSelectingJeepneyRoute = true;
      _errorMessage = null;
    });
    try {
      final selection = await Navigator.of(context).push<JeepneyRouteSelection>(
        MaterialPageRoute<JeepneyRouteSelection>(
          builder: (_) => JeepneyRouteSelectionScreen(
            origin: origin,
            destination: destination,
            currentPosition: _currentPosition == null
                ? null
                : LatLng(
                    _currentPosition!.latitude,
                    _currentPosition!.longitude,
                  ),
          ),
        ),
      );
      if (!mounted || selection == null) return;

      final route = selection.route;
      final selectedPath = selection.path;
      setState(() {
        _route = RoutePlan(
          origin: origin,
          destination: destination,
          points: selectedPath.points,
          distanceMeters: selectedPath.distanceMeters,
          durationSeconds: 0,
          jeepneyRouteId: route.id,
          jeepneyRouteNumber: route.number,
          jeepneyRouteName: route.name,
          jeepneyDirection: selectedPath.direction.name,
        );
        _searchResults = const [];
      });
    } finally {
      if (mounted) setState(() => _isSelectingJeepneyRoute = false);
    }
  }

  Future<void> _saveRoute() async {
    final route = _route;
    if (route == null) return;

    final nameController = TextEditingController(
      text: route.jeepneyRouteId == null
          ? ''
          : '${route.jeepneyRouteNumber} · ${route.jeepneyRouteName}',
    );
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
    final userPosition = _currentPosition;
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
      if (userPosition case final position?)
        Marker(
          point: LatLng(position.latitude, position.longitude),
          width: 52,
          height: 52,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer,
              border: Border.all(color: theme.colorScheme.surface, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Transform.rotate(
              angle: position.heading * 3.141592653589793 / 180,
              child: Icon(
                Icons.navigation,
                size: 28,
                color: theme.colorScheme.primary,
              ),
            ),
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
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _searchPlaces(),
                          decoration: const InputDecoration(
                            hintText: 'Search places in the Philippines',
                            prefixIcon: Icon(Icons.search),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Search places',
                        onPressed: _isSearching ? null : _searchPlaces,
                        icon: _isSearching
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.search),
                      ),
                    ],
                  ),
                  if (_searchResults.isNotEmpty)
                    Container(
                      constraints: const BoxConstraints(maxHeight: 180),
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _searchResults.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final result = _searchResults[index];
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.place_outlined),
                            title: Text(
                              result.label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () {
                              _searchController.text = result.label;
                              _selectPoint(result.location);
                              _mapController.move(result.location, 15);
                            },
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _isLocating
                        ? null
                        : () => _locateUser(selectAsOrigin: true),
                    icon: _isLocating
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location),
                    label: Text(
                      _isLocating
                          ? 'Finding your location…'
                          : 'Use my location',
                    ),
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
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter:
                          _origin ??
                          (userPosition == null
                              ? _defaultMapCenter
                              : LatLng(
                                  userPosition.latitude,
                                  userPosition.longitude,
                                )),
                      initialZoom: 13,
                      onMapReady: () {
                        _mapReady = true;
                        if (userPosition != null) {
                          _mapController.move(
                            LatLng(
                              userPosition.latitude,
                              userPosition.longitude,
                            ),
                            15,
                          );
                        }
                      },
                      onTap: (_, point) {
                        setState(() => _followUser = false);
                        _selectPoint(point);
                      },
                      onPositionChanged: (_, hasGesture) {
                        if (hasGesture) _followUser = false;
                      },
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
                      tooltip: 'Recenter on my location',
                      onPressed: _currentPosition == null
                          ? () => _locateUser(selectAsOrigin: false)
                          : () {
                              final position = _currentPosition!;
                              setState(() => _followUser = true);
                              _mapController.move(
                                LatLng(position.latitude, position.longitude),
                                15,
                              );
                            },
                      child: const Icon(Icons.my_location),
                    ),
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
              route.jeepneyRouteId == null
                  ? '${(route.distanceMeters / 1000).toStringAsFixed(1)} km · '
                        '${(route.durationSeconds / 60).round()} min driving estimate'
                  : '${route.jeepneyRouteNumber} · ${route.jeepneyRouteName}\n'
                        '${(route.distanceMeters / 1000).toStringAsFixed(1)} km '
                        'along selected jeepney path',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              route.jeepneyRouteId == null
                  ? 'This is a road-routing suggestion, not a jeepney or UV Express route.'
                  : 'Direction: ${JeepneyRouteDirection.values.firstWhere((direction) => direction.name == route.jeepneyDirection).label}. No travel-time estimate is available.',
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
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed:
                _isSelectingJeepneyRoute ||
                    _origin == null ||
                    _destination == null
                ? null
                : _selectJeepneyRoute,
            icon: _isSelectingJeepneyRoute
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.directions_transit),
            label: Text(
              _isSelectingJeepneyRoute
                  ? 'Loading jeepney routes…'
                  : 'Select jeepney route',
            ),
          ),
        ],
      ),
    );
  }
}
