import 'package:material_ui/material_ui.dart';

class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Premium')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Icon(
            Icons.workspace_premium,
            size: 64,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            'More for your daily commute',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'Premium is planned as a one-time unlock. Payment is not available '
            'in this app build.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          const _PremiumFeature(
            icon: Icons.route,
            title: 'Unlimited saved routes',
          ),
          const _PremiumFeature(
            icon: Icons.music_note,
            title: 'Custom alert sounds',
          ),
          const _PremiumFeature(
            icon: Icons.emergency_share,
            title: 'Emergency location sharing',
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: () {}, child: const Text('Unlock premium')),
          OutlinedButton(
            onPressed: () {},
            child: const Text('Restore purchase'),
          ),
          const SizedBox(height: 8),
          Text(
            'These buttons do not start a purchase.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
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
      leading: Icon(icon),
      title: Text(title),
      contentPadding: EdgeInsets.zero,
    );
  }
}
