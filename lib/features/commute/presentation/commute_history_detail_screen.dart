import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../app/app_widgets.dart';
import '../../routes/domain/route_plan.dart';
import '../../routes/presentation/route_planner_screen.dart';
import 'commute_history_providers.dart';

class CommuteHistoryDetailScreen extends ConsumerStatefulWidget {
  const CommuteHistoryDetailScreen({
    required this.userId,
    required this.commuteId,
    required this.data,
    super.key,
  });

  final String userId;
  final String commuteId;
  final Map<String, dynamic> data;

  @override
  ConsumerState<CommuteHistoryDetailScreen> createState() =>
      _CommuteHistoryDetailScreenState();
}

class _CommuteHistoryDetailScreenState
    extends ConsumerState<CommuteHistoryDetailScreen> {
  final _mapController = MapController();
  bool _mapReady = false;
  bool _isDeleting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _deleteHistory() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete commute history'),
        content: const Text(
          'This commute record and its alert locations will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete history'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    setState(() {
      _isDeleting = true;
      _errorMessage = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(commuteHistoryRepositoryProvider)
          .deleteHistory(userId: widget.userId, commuteId: widget.commuteId);
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Commute history deleted.')),
      );
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage =
              error.message ?? 'Commute history could not be deleted.',
        );
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  void _reuseRoute({
    required String name,
    required LatLng? origin,
    required LatLng? destination,
    required List<LatLng> geometry,
    required List<LatLng> viaPoints,
    required num? distanceMeters,
  }) {
    if (origin == null || destination == null || distanceMeters == null) {
      setState(() => _errorMessage = 'Route endpoints are unavailable.');
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoutePlannerScreen(
          userId: widget.userId,
          initialRoute: SavedRoute(
            id: '',
            name: name,
            plan: RoutePlan(
              origin: origin,
              destination: destination,
              points: geometry.length >= 2 ? geometry : [origin, destination],
              distanceMeters: distanceMeters.toDouble(),
              viaPoints: viaPoints,
            ),
          ),
        ),
      ),
    );
  }

  LatLng? _readCoordinate(Object? value) {
    if (value is GeoPoint) return LatLng(value.latitude, value.longitude);
    if (value is Map) {
      final latitude = value['latitude'];
      final longitude = value['longitude'];
      if (latitude is num && longitude is num) {
        return LatLng(latitude.toDouble(), longitude.toDouble());
      }
    }
    return null;
  }

  List<LatLng> _readGeometry(Object? value) {
    if (value is! List) return const [];
    final points = value.map(_readCoordinate).toList(growable: false);
    if (points.length < 2 || points.any((point) => point == null)) {
      return const [];
    }
    return points.cast<LatLng>();
  }

  List<LatLng> _readViaPoints(Object? value) {
    if (value is! List) return const [];
    final points = value.map(_readCoordinate).toList(growable: false);
    if (points.any((point) => point == null)) return const [];
    return points.cast<LatLng>();
  }

  List<LatLng> _mapPoints({
    required List<LatLng> geometry,
    required LatLng? origin,
    required LatLng? destination,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> events,
  }) {
    final points = [...geometry];
    if (origin != null) points.add(origin);
    if (destination != null) points.add(destination);
    for (final event in events) {
      final point = _readCoordinate(event.data()['coordinates']);
      if (point != null) points.add(point);
    }
    return points;
  }

  void _fitMap(List<LatLng> points) {
    if (!_mapReady || points.isEmpty) return;
    if (points.length == 1) {
      _mapController.move(points.single, 15);
      return;
    }
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: const EdgeInsets.all(48),
      ),
    );
  }

  String _formatDate(Object? value) {
    final date = value is Timestamp ? value.toDate().toLocal() : null;
    if (date == null) return 'Unavailable';
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  String _formatDuration(Object? value) {
    if (value is! num || value < 0) return 'Unavailable';
    final duration = Duration(seconds: value.round());
    if (duration.inHours > 0) {
      return '${duration.inHours} h ${duration.inMinutes.remainder(60)} min';
    }
    return '${duration.inMinutes} min';
  }

  String _formatDistance(double meters) => meters >= 1000
      ? '${(meters / 1000).toStringAsFixed(1)} km'
      : '${meters.round()} m';

  String _formatCoordinate(LatLng? point) {
    if (point == null) return 'Unavailable';
    return '${point.latitude.toStringAsFixed(5)}, '
        '${point.longitude.toStringAsFixed(5)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final routeName = widget.data['routeName'] is String
        ? widget.data['routeName'] as String
        : 'Commute';
    final origin = _readCoordinate(widget.data['startCoordinates']);
    final destination = _readCoordinate(widget.data['destinationCoordinates']);
    final geometry = _readGeometry(widget.data['geometry']);
    final viaPoints = _readViaPoints(widget.data['viaPoints']);
    final distanceMeters = widget.data['distanceMeters'];
    final key = (userId: widget.userId, commuteId: widget.commuteId);
    final alertEvents = ref.watch(commuteHistoryAlertEventsProvider(key));
    final eventDocuments = alertEvents.asData?.value ?? const [];
    final points = _mapPoints(
      geometry: geometry,
      origin: origin,
      destination: destination,
      events: eventDocuments,
    );

    ref.listen(commuteHistoryAlertEventsProvider(key), (previous, next) {
      next.whenData((events) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _fitMap(
              _mapPoints(
                geometry: geometry,
                origin: origin,
                destination: destination,
                events: events,
              ),
            );
          }
        });
      });
    });

    final markers = <Marker>[];
    if (origin != null) {
      markers.add(
        Marker(
          point: origin,
          width: 40,
          height: 40,
          child: Icon(
            Icons.trip_origin,
            size: 30,
            color: theme.colorScheme.primary,
          ),
        ),
      );
    }
    if (destination != null) {
      markers.add(
        Marker(
          point: destination,
          width: 44,
          height: 44,
          child: Icon(
            Icons.location_on,
            size: 38,
            color: theme.colorScheme.error,
          ),
        ),
      );
    }
    for (final event in eventDocuments) {
      final point = _readCoordinate(event.data()['coordinates']);
      if (point != null) markers.add(_alertMarker(event.data(), point, theme));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(routeName, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          SizedBox(
            height: 340,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: points.isEmpty
                      ? const LatLng(14.5995, 120.9842)
                      : points.first,
                  initialZoom: 13,
                  onMapReady: () {
                    _mapReady = true;
                    _fitMap(points);
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.karlito20.byahe_ping',
                  ),
                  if (geometry.length >= 2)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: geometry,
                          strokeWidth: 5,
                          color: theme.colorScheme.primary,
                        ),
                      ],
                    ),
                  MarkerLayer(markers: markers),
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
          ),
          if (geometry.length < 2) ...[
            const SizedBox(height: 10),
            const Text(
              'Route geometry is unavailable for this earlier commute record.',
            ),
          ],
          const SizedBox(height: 16),
          AppPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DetailRow(
                  label: 'Distance',
                  value: distanceMeters is num
                      ? _formatDistance(distanceMeters.toDouble())
                      : 'Unavailable',
                ),
                _DetailRow(
                  label: 'Duration',
                  value: _formatDuration(widget.data['durationSeconds']),
                ),
                _DetailRow(
                  label: 'Started',
                  value: _formatDate(widget.data['startedAt']),
                ),
                _DetailRow(
                  label: 'Completed',
                  value: _formatDate(widget.data['endedAt']),
                ),
                _DetailRow(
                  label: 'Starting point',
                  value: _formatCoordinate(origin),
                ),
                _DetailRow(
                  label: 'Destination',
                  value: _formatCoordinate(destination),
                ),
                _DetailRow(
                  label: 'Alerts recorded',
                  value: widget.data['alertCount'] is num
                      ? '${(widget.data['alertCount'] as num).round()}'
                      : 'Unavailable',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const AppSectionHeading(
            title: 'Alert locations',
            description: 'Recorded proximity and route deviation events.',
          ),
          const SizedBox(height: 10),
          alertEvents.when(
            data: (events) {
              if (events.isEmpty) {
                final alertCount = widget.data['alertCount'];
                return AppPanel(
                  child: Text(
                    alertCount is num && alertCount > 0
                        ? 'Alert locations are unavailable for this earlier record.'
                        : 'No alerts were recorded for this commute.',
                  ),
                );
              }
              return Column(
                children: [
                  for (final event in events)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppPanel(
                        padding: EdgeInsets.zero,
                        child: _alertListTile(event.data(), theme),
                      ),
                    ),
                ],
              );
            },
            error: (error, stackTrace) => AppPanel(
              child: Text(
                'Alert locations could not be loaded: $error',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(),
              ),
            ),
          ),
          if (_errorMessage case final message?) ...[
            const SizedBox(height: 10),
            Text(message, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => _reuseRoute(
              name: routeName,
              origin: origin,
              destination: destination,
              geometry: geometry,
              viaPoints: viaPoints,
              distanceMeters: distanceMeters is num ? distanceMeters : null,
            ),
            icon: const Icon(Icons.alt_route),
            label: const Text('Reuse route'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _isDeleting ? null : _deleteHistory,
            icon: _isDeleting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_outline),
            label: const Text('Delete history'),
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
          ),
        ],
      ),
    );
  }

  Marker _alertMarker(
    Map<String, dynamic> data,
    LatLng point,
    ThemeData theme,
  ) {
    final isProximity = data['type'] == 'destinationNearby';
    return Marker(
      point: point,
      width: 42,
      height: 42,
      child: Tooltip(
        message: isProximity ? 'Proximity alert' : 'Route deviation alert',
        child: Icon(
          isProximity
              ? Icons.notifications_active_rounded
              : Icons.alt_route_rounded,
          color: isProximity ? AppColors.success : theme.colorScheme.error,
          size: 30,
        ),
      ),
    );
  }

  Widget _alertListTile(Map<String, dynamic> data, ThemeData theme) {
    final isProximity = data['type'] == 'destinationNearby';
    final distance = data['distanceMeters'];
    final eventTime = data['occurredAt'];
    final coordinates = _readCoordinate(data['coordinates']);
    final time = _formatDate(eventTime);
    final distanceText = distance is num
        ? _formatDistance(distance.toDouble())
        : 'Unavailable';
    final coordinateText = coordinates == null
        ? 'Location unavailable'
        : _formatCoordinate(coordinates);

    return ListTile(
      isThreeLine: true,
      leading: Icon(
        isProximity
            ? Icons.notifications_active_rounded
            : Icons.alt_route_rounded,
        color: isProximity ? AppColors.success : theme.colorScheme.error,
      ),
      title: Text(isProximity ? 'Destination proximity' : 'Route deviation'),
      subtitle: Text(
        '$time\nDistance: $distanceText\nLocation: $coordinateText',
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(label, style: theme.textTheme.bodyMedium),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
