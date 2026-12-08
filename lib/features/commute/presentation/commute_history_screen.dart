import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_widgets.dart';
import 'commute_history_detail_screen.dart';
import 'commute_history_providers.dart';

class CommuteHistoryScreen extends ConsumerWidget {
  const CommuteHistoryScreen({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(commuteHistoryProvider(userId));
    return Scaffold(
      appBar: AppBar(title: const Text('Commute history')),
      body: history.when(
        data: (entries) {
          if (entries.isEmpty) {
            return const AppEmptyState(
              icon: Icons.history_rounded,
              title: 'No commute history',
              description: 'Completed commutes will be listed here.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              const AppSectionHeading(
                title: 'Commute history',
                description: 'Completed commute records.',
              ),
              const SizedBox(height: 14),
              for (final entry in entries) ...[
                Builder(
                  builder: (context) {
                    final data = entry.data();
                    final routeName = data['routeName'];
                    final startedAt = data['startedAt'];
                    final duration = data['durationSeconds'];
                    final alertCount = data['alertCount'];
                    final distance = data['distanceMeters'];
                    if (routeName is! String ||
                        startedAt is! Timestamp ||
                        duration is! num ||
                        alertCount is! num ||
                        distance is! num) {
                      return AppPanel(
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text('Invalid commute history entry'),
                            ),
                          ],
                        ),
                      );
                    }
                    final timestamp = startedAt.toDate().toLocal();
                    final formattedDate =
                        '${timestamp.year}-${timestamp.month.toString().padLeft(2, '0')}-'
                        '${timestamp.day.toString().padLeft(2, '0')} '
                        '${timestamp.hour.toString().padLeft(2, '0')}:'
                        '${timestamp.minute.toString().padLeft(2, '0')}';
                    final elapsed = Duration(seconds: duration.round());
                    final elapsedText = elapsed.inHours > 0
                        ? '${elapsed.inHours} h ${elapsed.inMinutes.remainder(60)} min'
                        : '${elapsed.inMinutes} min';
                    return AppPanel(
                      padding: EdgeInsets.zero,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CommuteHistoryDetailScreen(
                              userId: userId,
                              commuteId: entry.id,
                              data: data,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.directions_transit,
                                color: Theme.of(context).colorScheme.primary,
                                size: 28,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      routeName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      formattedDate,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Distance: ${(distance.toDouble() / 1000).toStringAsFixed(1)} km\n'
                                      'Duration: $elapsedText\n'
                                      'Alerts: ${alertCount.round()}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
        error: (error, stackTrace) => AppEmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load commute history',
          description: error.toString(),
          action: FilledButton.icon(
            onPressed: () => ref.invalidate(commuteHistoryProvider(userId)),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ),
        loading: () => const Center(
          child: SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      ),
    );
  }
}
