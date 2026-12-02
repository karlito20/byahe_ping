import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
            return const Center(
              child: Text('Completed commutes will appear here.'),
            );
          }
          return ListView.separated(
            itemCount: entries.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final data = entries[index].data();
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
                return const ListTile(
                  leading: Icon(Icons.error_outline),
                  title: Text('Invalid commute history entry'),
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
              return ListTile(
                leading: const Icon(Icons.directions_transit),
                title: Text(routeName),
                subtitle: Text(
                  '$formattedDate\n'
                  '${(distance.toDouble() / 1000).toStringAsFixed(1)} km · '
                  '$elapsedText · ${alertCount.round()} alerts',
                ),
                isThreeLine: true,
              );
            },
          );
        },
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load commute history: $error'),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}
