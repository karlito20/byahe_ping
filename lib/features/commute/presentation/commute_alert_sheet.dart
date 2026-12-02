import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/domain/alert_settings.dart';
import '../domain/route_monitor.dart';
import '../services/alert_notification_service.dart';

Future<void> presentCommuteAlert({
  required BuildContext context,
  required CommuteAlert alert,
  required AlertSettings settings,
  required AlertNotificationService notificationService,
}) async {
  if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
    switch (alert.type) {
      case CommuteAlertType.destinationNearby:
        await notificationService.showDestinationAlert(
          alert.distanceMeters,
          soundEnabled: settings.soundEnabled,
          vibrationEnabled: settings.vibrationEnabled,
        );
      case CommuteAlertType.routeDeviation:
        await notificationService.showRouteDeviationAlert(
          alert.distanceMeters,
          soundEnabled: settings.soundEnabled,
          vibrationEnabled: settings.vibrationEnabled,
        );
    }
    return;
  }

  if (settings.soundEnabled) {
    await SystemSound.play(SystemSoundType.alert);
  }
  if (settings.vibrationEnabled) {
    await HapticFeedback.vibrate();
  }
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => CommuteAlertSheet(alert: alert),
  );
}

class CommuteAlertSheet extends StatelessWidget {
  const CommuteAlertSheet({required this.alert, super.key});

  final CommuteAlert alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDestination = alert.type == CommuteAlertType.destinationNearby;
    final title = isDestination ? 'Destination nearby' : 'Route deviation';
    final message = isDestination
        ? 'You are ${alert.distanceMeters.round()} m from your destination. '
              'Get ready to alight.'
        : 'You are ${alert.distanceMeters.round()} m from your saved reference '
              'route.';

    return DraggableScrollableSheet(
      initialChildSize: 0.42,
      minChildSize: 0.28,
      maxChildSize: 0.75,
      expand: false,
      builder: (context, scrollController) {
        return Material(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant.withValues(
                      alpha: 0.4,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              CircleAvatar(
                radius: 32,
                backgroundColor: isDestination
                    ? theme.colorScheme.primaryContainer
                    : theme.colorScheme.errorContainer,
                child: Icon(
                  isDestination ? Icons.location_on : Icons.alt_route,
                  size: 32,
                  color: isDestination
                      ? theme.colorScheme.onPrimaryContainer
                      : theme.colorScheme.onErrorContainer,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Got it'),
              ),
            ],
          ),
        );
      },
    );
  }
}
