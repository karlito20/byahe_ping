import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load alert settings: $error'),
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
      padding: const EdgeInsets.all(20),
      children: [
        Text('Destination alert', style: theme.textTheme.titleLarge),
        Text(
          'Notify when you are within $_destinationRadiusMeters m of your '
          'destination.',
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
        const Divider(height: 32),
        Text('Route deviation', style: theme.textTheme.titleLarge),
        Text(
          'Alert when you are more than $_deviationThresholdMeters m from the '
          'reference route for $_consecutiveReadings consecutive readings.',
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
        Text('Consecutive readings: $_consecutiveReadings'),
        Slider(
          value: _consecutiveReadings.toDouble(),
          min: 1,
          max: 10,
          divisions: 9,
          label: '$_consecutiveReadings',
          onChanged: (value) =>
              setState(() => _consecutiveReadings = value.round()),
        ),
        const Divider(height: 32),
        Text('Notification behavior', style: theme.textTheme.titleLarge),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Sound'),
          value: _soundEnabled,
          onChanged: (value) => setState(() => _soundEnabled = value),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Vibration'),
          value: _vibrationEnabled,
          onChanged: (value) => setState(() => _vibrationEnabled = value),
        ),
        const SizedBox(height: 8),
        Text('Preview alerts', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _isPreviewing
              ? null
              : () => _previewAlert(CommuteAlertType.destinationNearby),
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('Test destination alert'),
        ),
        OutlinedButton.icon(
          onPressed: _isPreviewing
              ? null
              : () => _previewAlert(CommuteAlertType.routeDeviation),
          icon: const Icon(Icons.alt_route),
          label: const Text('Test route deviation alert'),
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
