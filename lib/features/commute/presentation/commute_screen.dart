import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../app/app_widgets.dart';
import '../data/commute_history_repository.dart';
import '../../routes/domain/route_plan.dart';
import '../../settings/domain/alert_settings.dart';
import '../../settings/providers/alert_settings_providers.dart';
import '../domain/route_monitor.dart';
import '../providers/commute_providers.dart';
import 'commute_history_providers.dart';
import 'commute_alert_sheet.dart';
import '../services/alert_notification_service.dart';
import '../services/location_service.dart';

enum _CommuteStatus { idle, running, paused, ended }

class CommuteScreen extends ConsumerStatefulWidget {
  const CommuteScreen({required this.route, required this.userId, super.key});

  final SavedRoute route;
  final String userId;

  @override
  ConsumerState<CommuteScreen> createState() => _CommuteScreenState();
}

class _CommuteScreenState extends ConsumerState<CommuteScreen> {
  final _mapController = MapController();
  StreamSubscription<Position>? _positionSubscription;
  RouteMonitor? _monitor;
  RouteMonitorUpdate? _monitorUpdate;
  Position? _position;
  _CommuteStatus _status = _CommuteStatus.idle;
  String? _errorMessage;
  String? _lastAlertMessage;
  bool _showLocationSettingsButton = false;
  bool _showAppSettingsButton = false;
  bool _isStarting = false;
  bool _isEnding = false;
  bool _followUser = true;
  bool _mapReady = false;
  DateTime? _startedAt;
  int _alertCount = 0;
  final List<CommuteAlertRecord> _alertEvents = [];
  AlertSettings? _alertSettings;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_startMonitoring());
    });
  }

  bool get _hasActiveSession =>
      _status == _CommuteStatus.running || _status == _CommuteStatus.paused;

  Future<void> _startMonitoring() async {
    setState(() {
      _isStarting = true;
      _errorMessage = null;
      _showLocationSettingsButton = false;
      _showAppSettingsButton = false;
    });
    try {
      final userSettings = await ref
          .read(alertSettingsRepositoryProvider)
          .watchSettings(widget.userId)
          .first;
      await ref.read(locationServiceProvider).ensureBackgroundLocationAccess();
      await ref.read(alertNotificationServiceProvider).ensureReady();

      _monitor ??= RouteMonitor(
        route: widget.route.plan.points,
        destinationRadiusMeters: userSettings.destinationRadiusMeters
            .toDouble(),
        deviationThresholdMeters: userSettings.deviationThresholdMeters
            .toDouble(),
        consecutiveDeviationReadings: userSettings.consecutiveDeviationReadings,
      );
      final initialPosition = await ref
          .read(locationServiceProvider)
          .getCurrentPosition();
      _position = initialPosition;
      final initialUpdate = _monitor!.update(
        LatLng(initialPosition.latitude, initialPosition.longitude),
        horizontalAccuracyMeters: initialPosition.accuracy,
      );
      _monitorUpdate = initialUpdate;
      _recordAlertEvents(initialUpdate, initialPosition);
      _alertCount += initialUpdate.alerts.length;
      final startedAt = _startedAt ?? DateTime.now();
      if (_startedAt == null) {
        await ref
            .read(activeCommuteRepositoryProvider)
            .start(
              userId: widget.userId,
              savedRoute: widget.route,
              startedAt: startedAt,
            );
      } else {
        await ref
            .read(activeCommuteRepositoryProvider)
            .setStatus(userId: widget.userId, status: 'active');
      }
      await _positionSubscription?.cancel();
      _positionSubscription = ref
          .read(locationServiceProvider)
          .positionStream()
          .listen(_handlePosition, onError: _handleLocationError);
      if (mounted) {
        setState(() {
          _status = _CommuteStatus.running;
          _alertSettings = userSettings;
          _startedAt ??= startedAt;
          _isStarting = false;
        });
        for (final alert in initialUpdate.alerts) {
          unawaited(_sendAlert(alert));
        }
      }
    } on LocationAccessException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.message;
          _showLocationSettingsButton = error.openLocationSettings;
          _showAppSettingsButton = error.openAppSettings;
          _isStarting = false;
        });
      }
    } on NotificationPermissionException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.toString();
          _isStarting = false;
        });
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage =
              error.message ?? 'Commute settings could not be loaded.';
          _isStarting = false;
        });
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage =
              error.message ?? 'Android could not start location monitoring.';
          _isStarting = false;
        });
      }
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _errorMessage = 'No GPS fix was received. Move outdoors or check device location.';
          _isStarting = false;
        });
      }
    }
  }

  void _handlePosition(Position position) {
    if (!mounted || _status != _CommuteStatus.running) return;
    final monitor = _monitor;
    if (monitor == null) return;

    final point = LatLng(position.latitude, position.longitude);
    final update = monitor.update(
      point,
      horizontalAccuracyMeters: position.accuracy,
    );
    _recordAlertEvents(update, position);
    setState(() {
      _position = position;
      _monitorUpdate = update;
      _alertCount += update.alerts.length;
    });
    if (_followUser && _mapReady) {
      _mapController.move(point, 16);
    }
    for (final alert in update.alerts) {
      unawaited(_sendAlert(alert));
    }
  }

  void _recordAlertEvents(RouteMonitorUpdate update, Position position) {
    for (final alert in update.alerts) {
      _alertEvents.add(
        CommuteAlertRecord(
          type: alert.type,
          distanceMeters: alert.distanceMeters,
          position: LatLng(position.latitude, position.longitude),
          occurredAt: DateTime.now(),
        ),
      );
    }
  }

  void _handleLocationError(Object error) {
    if (!mounted) return;
    setState(() {
      _errorMessage = 'Location updates stopped: $error';
      _status = _CommuteStatus.paused;
    });
    unawaited(_positionSubscription?.cancel());
    _positionSubscription = null;
    unawaited(_markCommutePaused());
  }

  Future<void> _markCommutePaused() async {
    try {
      await ref
          .read(activeCommuteRepositoryProvider)
          .setStatus(userId: widget.userId, status: 'paused');
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage =
              error.message ?? 'The paused commute state could not be saved.',
        );
      }
    }
  }

  Future<void> _sendAlert(CommuteAlert alert) async {
    try {
      await presentCommuteAlert(
        context: context,
        alert: alert,
        settings: _alertSettings ?? const AlertSettings(),
        notificationService: ref.read(alertNotificationServiceProvider),
      );
      if (mounted) {
        setState(
          () => _lastAlertMessage =
              alert.type == CommuteAlertType.destinationNearby
              ? 'Destination nearby'
              : 'Route deviation detected',
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage =
              error.message ?? 'Could not display a commute alert.',
        );
      }
    }
  }

  Future<void> _pauseMonitoring() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    try {
      await ref
          .read(activeCommuteRepositoryProvider)
          .setStatus(userId: widget.userId, status: 'paused');
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage =
              error.message ?? 'The paused commute state could not be saved.',
        );
      }
    }
    if (mounted) setState(() => _status = _CommuteStatus.paused);
  }

  Future<void> _endMonitoring() async {
    if (_isEnding || _status == _CommuteStatus.ended) return;
    if (mounted) setState(() => _isEnding = true);
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    final startedAt = _startedAt;
    if (startedAt != null) {
      try {
        await ref
            .read(commuteHistoryRepositoryProvider)
            .saveCompletedCommute(
              userId: widget.userId,
              savedRouteId: widget.route.id.isEmpty ? null : widget.route.id,
              routeName: widget.route.name,
              route: widget.route.plan,
              startedAt: startedAt,
              durationSeconds: DateTime.now().difference(startedAt).inSeconds,
              alertCount: _alertCount,
              distanceMeters: widget.route.plan.distanceMeters,
              alertEvents: List.unmodifiable(_alertEvents),
            );
      } on FirebaseException catch (error) {
        if (mounted) {
          setState(
            () => _errorMessage =
                error.message ?? 'Commute history could not be saved.',
          );
        }
      }
      try {
        await ref.read(activeCommuteRepositoryProvider).end(widget.userId);
      } on FirebaseException catch (error) {
        if (mounted) {
          setState(
            () => _errorMessage =
                error.message ?? 'The active commute could not be cleared.',
          );
        }
      }
    }
    if (mounted) {
      setState(() {
        _status = _CommuteStatus.ended;
        _isEnding = false;
      });
    }
  }

  Future<void> _openRequiredSettings({required bool locationServices}) async {
    final service = ref.read(locationServiceProvider);
    if (locationServices) {
      await service.openLocationSettings();
    } else {
      await service.openAppSettings();
    }
  }

  Future<void> _endAndExit() async {
    await _endMonitoring();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    unawaited(_positionSubscription?.cancel());
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final route = widget.route.plan;
    final currentPoint = _position == null
        ? null
        : LatLng(_position!.latitude, _position!.longitude);
    final statusColor = switch (_status) {
      _CommuteStatus.running => AppColors.success,
      _CommuteStatus.paused => theme.colorScheme.primary,
      _CommuteStatus.ended => theme.colorScheme.onSurfaceVariant,
      _CommuteStatus.idle => theme.colorScheme.primary,
    };

    return PopScope(
      canPop: !_hasActiveSession && !_isStarting,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _hasActiveSession) unawaited(_endAndExit());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.route.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: route.origin,
                          initialZoom: 14,
                          onMapReady: () {
                            _mapReady = true;
                            final position = _position;
                            if (position != null) {
                              _mapController.move(
                                LatLng(position.latitude, position.longitude),
                                16,
                              );
                            } else {
                              _mapController.fitCamera(
                                CameraFit.bounds(
                                  bounds: LatLngBounds.fromPoints(route.points),
                                  padding: const EdgeInsets.all(44),
                                ),
                              );
                            }
                          },
                          onPositionChanged: (_, hasGesture) {
                            if (hasGesture) _followUser = false;
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.karlito20.byahe_ping',
                          ),
                          PolylineLayer(
                            polylines: [
                              Polyline(
                                points: route.points,
                                strokeWidth: 5,
                                color: theme.colorScheme.primary,
                              ),
                            ],
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: route.origin,
                                width: 36,
                                height: 36,
                                child: Icon(
                                  Icons.trip_origin,
                                  color: theme.colorScheme.primary,
                                  size: 28,
                                ),
                              ),
                              Marker(
                                point: route.destination,
                                width: 40,
                                height: 40,
                                child: Icon(
                                  Icons.location_on,
                                  color: theme.colorScheme.error,
                                  size: 36,
                                ),
                              ),
                              if (currentPoint case final point?)
                                Marker(
                                  point: point,
                                  width: 56,
                                  height: 56,
                                  child: SizedBox.square(
                                    dimension: 56,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Container(
                                          width: 52,
                                          height: 52,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: theme.colorScheme.primary
                                                .withValues(alpha: 0.16),
                                            border: Border.all(
                                              color: theme.colorScheme.surface,
                                              width: 2,
                                            ),
                                          ),
                                        ),
                                        Transform.rotate(
                                          angle:
                                              (_position?.heading ?? 0) *
                                              3.141592653589793 /
                                              180,
                                          child: Icon(
                                            Icons.navigation_rounded,
                                            color: theme.colorScheme.primary,
                                            size: 32,
                                          ),
                                        ),
                                        Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: theme.colorScheme.primary,
                                            border: Border.all(
                                              color: theme.colorScheme.surface,
                                              width: 2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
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
                    Positioned(
                      top: 14,
                      left: 16,
                      right: 16,
                      child: AppPanel(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                AppStatusBadge(
                                  label: _isStarting
                                      ? 'Starting'
                                      : _statusLabel,
                                  color: statusColor,
                                ),
                                const Spacer(),
                                if (_status == _CommuteStatus.running)
                                  Icon(
                                    Icons.gps_fixed,
                                    size: 18,
                                    color: AppColors.success,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _monitorUpdate == null
                                  ? 'Remaining distance'
                                  : _formatDistance(
                                      _monitorUpdate!.distanceRemainingMeters,
                                    ),
                              style: theme.textTheme.headlineLarge?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            Text(
                              _monitorUpdate == null
                                  ? 'Waiting for GPS location data'
                                  : 'to destination',
                              style: theme.textTheme.bodySmall,
                            ),
                            if (_lastAlertMessage case final message?) ...[
                              const SizedBox(height: 10),
                              Text(
                                message,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
                            if (_errorMessage case final message?) ...[
                              const SizedBox(height: 10),
                              Text(
                                message,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ],
                            if (_showLocationSettingsButton ||
                                _showAppSettingsButton) ...[
                              const SizedBox(height: 10),
                              OutlinedButton(
                                onPressed: () => _openRequiredSettings(
                                  locationServices: _showLocationSettingsButton,
                                ),
                                child: Text(
                                  _showLocationSettingsButton
                                      ? 'Open location settings'
                                      : 'Open app settings',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 16,
                      bottom: 14,
                      child: FloatingActionButton.small(
                        heroTag: 'commute_recenter',
                        tooltip: 'Recenter map on current location',
                        onPressed: () {
                          final position = _position;
                          if (position == null) return;
                          setState(() => _followUser = true);
                          _mapController.move(
                            LatLng(position.latitude, position.longitude),
                            16,
                          );
                        },
                        child: const Icon(Icons.my_location),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: _buildControls(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _statusLabel => switch (_status) {
    _CommuteStatus.idle => 'Monitoring ready',
    _CommuteStatus.running => 'Commute monitoring active',
    _CommuteStatus.paused => 'Commute monitoring paused',
    _CommuteStatus.ended => 'Commute ended',
  };

  String _formatDistance(double meters) {
    if (meters >= 1000) return '${(meters / 1000).toStringAsFixed(1)} km';
    return '${meters.round()} m';
  }

  Widget _buildControls() {
    final theme = Theme.of(context);
    return switch (_status) {
      _CommuteStatus.idle => FilledButton.icon(
        onPressed: _isStarting ? null : _startMonitoring,
        icon: _isStarting
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.play_arrow),
        label: Text(_isStarting ? 'Starting monitoring…' : 'Retry monitoring'),
      ),
      _CommuteStatus.running => Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _pauseMonitoring,
              icon: const Icon(Icons.pause),
              label: const Text('Pause'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.error,
                foregroundColor: theme.colorScheme.onError,
              ),
              onPressed: _isEnding ? null : _endMonitoring,
              icon: const Icon(Icons.stop),
              label: const Text('End commute'),
            ),
          ),
        ],
      ),
      _CommuteStatus.paused => Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _isStarting ? null : _startMonitoring,
              icon: const Icon(Icons.play_arrow),
              label: Text(_isStarting ? 'Resuming…' : 'Resume'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.error,
                foregroundColor: theme.colorScheme.onError,
              ),
              onPressed: _isEnding ? null : _endMonitoring,
              icon: const Icon(Icons.stop),
              label: const Text('End commute'),
            ),
          ),
        ],
      ),
      _CommuteStatus.ended => FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Done'),
      ),
    };
  }
}
