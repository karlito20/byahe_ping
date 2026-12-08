import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/route_plan.dart';
import '../providers/route_providers.dart';
import '../../commute/presentation/commute_screen.dart';
import 'route_planner_screen.dart';

class SavedRoutesScreen extends ConsumerWidget {
  const SavedRoutesScreen({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(savedRoutesProvider(userId));
    return Scaffold(
      appBar: AppBar(title: const Text('Saved routes')),
      body: routes.when(
        data: (items) {
          if (items.isEmpty) {
            return const Center(child: Text('You have no saved routes yet.'));
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final route = items[index];
              return ListTile(
                leading: const Icon(Icons.route),
                title: Text(route.name),
                subtitle: Text(
                  route.plan.jeepneyRouteId == null
                      ? '${(route.plan.distanceMeters / 1000).toStringAsFixed(1)} km · '
                            '${(route.plan.durationSeconds / 60).round()} min driving estimate'
                      : 'Jeepney ${route.plan.jeepneyRouteNumber} · '
                            '${(route.plan.distanceMeters / 1000).toStringAsFixed(1)} km along route',
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        RoutePlannerScreen(userId: userId, initialRoute: route),
                  ),
                ),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: 'Start commute',
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              CommuteScreen(route: route, userId: userId),
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow),
                    ),
                    IconButton(
                      tooltip: 'Delete route',
                      onPressed: () => _deleteRoute(context, ref, route),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              );
            },
          );
        },
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load saved routes: $error'),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Future<void> _deleteRoute(
    BuildContext context,
    WidgetRef ref,
    SavedRoute route,
  ) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete saved route?'),
        content: Text('“${route.name}” will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(savedRoutesRepositoryProvider)
          .deleteRoute(userId: userId, routeId: route.id);
    } on FirebaseException catch (error) {
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              error.message ??
                  'The route could not be deleted (${error.code}).',
            ),
          ),
        );
      }
    }
  }
}
