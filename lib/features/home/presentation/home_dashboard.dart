import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_widgets.dart';
import '../../premium/presentation/premium_screen.dart';
import '../../routes/presentation/route_planner_screen.dart';
import '../../routes/presentation/saved_routes_screen.dart';

class HomeDashboard extends StatelessWidget {
  const HomeDashboard({required this.user, super.key});

  final User user;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Byahe Ping')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Text(
              'Commute planning',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Route planning and location monitoring.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            AppPanel(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.near_me_outlined,
                        color: Theme.of(context).colorScheme.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Start a commute',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              user.email ?? 'Account',
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RoutePlannerScreen(userId: user.uid),
                      ),
                    ),
                    icon: const Icon(Icons.add_road),
                    label: const Text('Start commute'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            AppSectionHeading(
              title: 'Commute management',
              description:
                  'Saved destinations and premium feature information.',
            ),
            const SizedBox(height: 12),
            AppPanel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.bookmark_outline,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: const Text('Saved routes'),
                    subtitle: const Text(
                      'Stored destinations for route planning',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SavedRoutesScreen(userId: user.uid),
                      ),
                    ),
                  ),
                  const Divider(height: 1, indent: 56),
                  ListTile(
                    leading: Icon(
                      Icons.workspace_premium_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: const Text('Byahe Ping Premium'),
                    subtitle: const Text('Planned premium features'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PremiumScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
