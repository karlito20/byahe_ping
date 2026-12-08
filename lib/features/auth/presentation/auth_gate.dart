import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_widgets.dart';
import '../../../features/home/presentation/home_screen.dart';
import '../providers/auth_providers.dart';
import 'auth_screen.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    return authState.when(
      data: (user) =>
          user == null ? const AuthScreen() : HomeScreen(user: user),
      error: (error, stackTrace) => Scaffold(
        body: AppEmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Unable to load sign-in status',
          description: error.toString(),
          action: FilledButton.icon(
            onPressed: () => ref.invalidate(authStateProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ),
      ),
      loading: () => const Scaffold(
        body: Center(
          child: SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      ),
    );
  }
}
