import 'package:material_ui/material_ui.dart';

import '../features/auth/presentation/auth_gate.dart';

class ByahePingApp extends StatelessWidget {
  const ByahePingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Byahe Ping',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}
