import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_widgets.dart';
import '../domain/alert_settings.dart';
import '../providers/alert_settings_providers.dart';
import '../../commute/domain/route_monitor.dart';
import '../../commute/presentation/commute_alert_sheet.dart';
import '../../commute/providers/commute_providers.dart';

class AlertSettingsScreen extends ConsumerWidget {
  const AlertSettingsScreen({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(alertSettingsProvider(userId));
    return Scaffold(
      appBar: AppBar(title: const Text('Alert settings')),
      body: settings.when(
        data: (value) => _AlertSettingsForm(
          key: ValueKey(value.hashCode),
          userId: userId,
          initialSettings: value,
        ),
        error: (error, stackTrace) => AppEmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load alert settings',
          description: error.toString(),
          action: FilledButton.icon(
            onPressed: () => ref.invalidate(alertSettingsProvider(userId)),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _AlertSettingsForm extends ConsumerStatefulWidget {
  const _AlertSettingsForm({
    required this.userId,
    required this.initialSettings,
    super.key,
  });

  final String userId;
  final AlertSettings initialSettings;

  @override
  ConsumerState<_AlertSettingsForm> createState() => _AlertSettingsFormState();
}

class _AlertSettingsFormState extends ConsumerState<_AlertSettingsForm> {
  late int _destinationRadiusMeters =
      widget.initialSettings.destinationRadiusMeters;
  late int _deviationThresholdMeters =
      widget.initialSettings.deviationThresholdMeters;
  late int _consecutiveReadings =
      widget.initialSettings.consecutiveDeviationReadings;
  late bool _soundEnabled = widget.initialSettings.soundEnabled;
  late bool _vibrationEnabled = widget.initialSettings.vibrationEnabled;
  bool _isSaving = false;
  bool _isPreviewing = false;
  String? _errorMessage;

  Future<void> _save() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    final settings = AlertSettings(
      destinationRadiusMeters: _destinationRadiusMeters,
      deviationThresholdMeters: _deviationThresholdMeters,
      consecutiveDeviationReadings: _consecutiveReadings,
      soundEnabled: _soundEnabled,
      vibrationEnabled: _vibrationEnabled,
    );

    try {
      await ref
          .read(alertSettingsRepositoryProvider)
          .saveSettings(widget.userId, settings);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Alert settings saved.')));
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage =
              error.message ?? 'Settings could not be saved (${error.code}).',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _previewAlert(CommuteAlertType type) async {
    setState(() {
      _isPreviewing = true;
      _errorMessage = null;
    });
    try {
      await presentCommuteAlert(
        context: context,
        alert: CommuteAlert(
          type: type,
          distanceMeters: type == CommuteAlertType.destinationNearby
              ? 350
              : 220,
        ),
        settings: AlertSettings(
          destinationRadiusMeters: _destinationRadiusMeters,
          deviationThresholdMeters: _deviationThresholdMeters,
          consecutiveDeviationReadings: _consecutiveReadings,
          soundEnabled: _soundEnabled,
          vibrationEnabled: _vibrationEnabled,
        ),
        notificationService: ref.read(alertNotificationServiceProvider),
      );
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage =
              error.message ?? 'The alert preview could not be played.',
        );
      }
    } finally {
      if (mounted) setState(() => _isPreviewing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        AppSectionHeading(
          title: 'Destination proximity',
          description: 'Set the distance threshold for a destination alert.',
        ),
        const SizedBox(height: 12),
        AppPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Alert distance', style: theme.textTheme.bodyMedium),
                  Text(
                    '$_destinationRadiusMeters m',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _destinationRadiusMeters.toDouble(),
                min: 100,
                max: 2000,
                divisions: 38,
                label: '$_destinationRadiusMeters m',
                onChanged: (value) =>
                    setState(() => _destinationRadiusMeters = value.round()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        AppSectionHeading(
          title: 'Route deviation',
          description: 'Require consecutive accurate location readings to reduce false alerts.',
        ),
        const SizedBox(height: 12),
        AppPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Distance from route',
                    style: theme.textTheme.bodyMedium,
                  ),
                  Text(
                    '$_deviationThresholdMeters m',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _deviationThresholdMeters.toDouble(),
                min: 50,
                max: 1000,
                divisions: 19,
                label: '$_deviationThresholdMeters m',
                onChanged: (value) =>
                    setState(() => _deviationThresholdMeters = value.round()),
              ),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Consecutive readings',
                    style: theme.textTheme.bodyMedium,
                  ),
                  Text(
                    '$_consecutiveReadings',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _consecutiveReadings.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                label: '$_consecutiveReadings',
                onChanged: (value) =>
                    setState(() => _consecutiveReadings = value.round()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        AppSectionHeading(
          title: 'Notification behavior',
          description: 'Configure sound and vibration behavior for alerts.',
        ),
        const SizedBox(height: 12),
        AppPanel(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Sound'),
                subtitle: const Text('Play a tone when an alert is triggered'),
                value: _soundEnabled,
                onChanged: (value) => setState(() => _soundEnabled = value),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              SwitchListTile(
                title: const Text('Vibration'),
                subtitle: const Text('Vibration feedback for commute alerts'),
                value: _vibrationEnabled,
                onChanged: (value) => setState(() => _vibrationEnabled = value),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        AppSectionHeading(
          title: 'Alert preview',
          description: 'Test alert sound and vibration on this device.',
        ),
        const SizedBox(height: 12),
        AppPanel(
          child: Column(
            children: [
              OutlinedButton.icon(
                onPressed: _isPreviewing
                    ? null
                    : () => _previewAlert(CommuteAlertType.destinationNearby),
                icon: const Icon(Icons.notifications_none_rounded),
                label: const Text('Test destination alert'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _isPreviewing
                    ? null
                    : () => _previewAlert(CommuteAlertType.routeDeviation),
                icon: const Icon(Icons.alt_route),
                label: const Text('Test route alert'),
              ),
            ],
          ),
        ),
        if (_errorMessage case final message?) ...[
          const SizedBox(height: 8),
          Text(message, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _isSaving ? null : _save,
          child: _isSaving
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save settings'),
        ),
      ],
    );
  }
}
