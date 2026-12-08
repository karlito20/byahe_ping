import 'package:material_ui/material_ui.dart';

import '../../../app/app_widgets.dart';

class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Premium')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          AppPanel(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.workspace_premium_outlined,
                      color: Theme.of(context).colorScheme.primary,
                      size: 32,
                    ),
                    const Spacer(),
                    AppStatusBadge(
                      label: 'Planned',
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Premium',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'A planned one-time purchase providing access to additional commute features.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const AppSectionHeading(title: 'Planned features'),
          const SizedBox(height: 12),
          AppPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: const [
                _PremiumFeature(
                  icon: Icons.route_outlined,
                  title: 'Unlimited saved routes',
                ),
                Divider(height: 1, indent: 56),
                _PremiumFeature(
                  icon: Icons.music_note_outlined,
                  title: 'Custom alert sounds',
                ),
                Divider(height: 1, indent: 56),
                _PremiumFeature(
                  icon: Icons.emergency_share_outlined,
                  title: 'Emergency location sharing',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PremiumFeature extends StatelessWidget {
  const _PremiumFeature({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title),
    );
  }
}
