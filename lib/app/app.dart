import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/presentation/auth_gate.dart';
import '../features/auth/providers/auth_providers.dart';
import '../features/settings/providers/appearance_settings_providers.dart';
import 'app_theme.dart';

class ByahePingApp extends ConsumerWidget {
  const ByahePingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).asData?.value;
    final themeMode = user == null
        ? ThemeMode.system
        : ref.watch(appearanceThemeModeProvider(user.uid)).asData?.value ??
              ThemeMode.system;
    return MaterialApp(
      title: 'Byahe Ping',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: const AuthGate(),
    );
  }
}
