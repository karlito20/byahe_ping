import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_widgets.dart';
import '../domain/route_plan.dart';
import '../providers/route_providers.dart';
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
            return const AppEmptyState(
              icon: Icons.route_outlined,
              title: 'No saved routes',
              description:
                  'Saved destinations will appear here after a route is saved.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              const AppSectionHeading(
                title: 'Saved routes',
                description: 'Destinations available for route planning.',
              ),
              const SizedBox(height: 14),
              for (final route in items) ...[
                AppPanel(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: ListTile(
                    leading: Icon(
                      Icons.route_outlined,
                      color: Theme.of(context).colorScheme.primary,
                      size: 28,
                    ),
                    title: Text(route.name),
                    subtitle: Text(
                      '${(route.plan.distanceMeters / 1000).toStringAsFixed(1)} km route',
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RoutePlannerScreen(
                          userId: userId,
                          initialRoute: route,
                        ),
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: 'Delete route',
                      onPressed: () => _deleteRoute(context, ref, route),
                      icon: const Icon(Icons.delete_outline),
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
        error: (error, stackTrace) => AppEmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load saved routes',
          description: error.toString(),
          action: FilledButton.icon(
            onPressed: () => ref.invalidate(savedRoutesProvider(userId)),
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
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete route'),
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
