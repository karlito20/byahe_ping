import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/presentation/auth_error_message.dart';
import '../../auth/providers/auth_providers.dart';
import '../../premium/presentation/premium_screen.dart';
import '../providers/account_providers.dart';

class AccountSettingsScreen extends ConsumerWidget {
  const AccountSettingsScreen({required this.user, super.key});

  final User user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(accountDisplayNameProvider(user.uid));
    return Scaffold(
      appBar: AppBar(title: const Text('Account settings')),
      body: name.when(
        data: (displayName) => _AccountSettingsForm(
          key: ValueKey(displayName),
          user: user,
          displayName: displayName ?? _emailName(user.email),
        ),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load account settings: $error'),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  String _emailName(String? email) {
    if (email == null || !email.contains('@')) return '';
    return email.substring(0, email.indexOf('@'));
  }
}

class _AccountSettingsForm extends ConsumerStatefulWidget {
  const _AccountSettingsForm({
    required this.user,
    required this.displayName,
    super.key,
  });

  final User user;
  final String displayName;

  @override
  ConsumerState<_AccountSettingsForm> createState() =>
      _AccountSettingsFormState();
}

class _AccountSettingsFormState extends ConsumerState<_AccountSettingsForm> {
  late final _nameController = TextEditingController(text: widget.displayName);
  bool _isSaving = false;
  bool _isSendingReset = false;
  bool _isSigningOut = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final displayName = _nameController.text.trim();
    if (displayName.isEmpty || displayName.length > 100) {
      setState(() => _errorMessage = 'Enter a name of 1–100 characters.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(accountRepositoryProvider)
          .updateDisplayName(userId: widget.user.uid, displayName: displayName);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Account name updated.')));
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage =
              error.message ?? 'Account name could not be updated.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _sendPasswordReset() async {
    final email = widget.user.email;
    if (email == null) {
      setState(() => _errorMessage = 'This account has no email address.');
      return;
    }
    setState(() {
      _isSendingReset = true;
      _errorMessage = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password reset email sent.')),
        );
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _errorMessage = authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _isSendingReset = false);
    }
  }

  Future<void> _signOut() async {
    setState(() {
      _isSigningOut = true;
      _errorMessage = null;
    });
    try {
      await ref.read(authRepositoryProvider).signOut();
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = authErrorMessage(error);
          _isSigningOut = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        CircleAvatar(
          radius: 36,
          child: Text(
            _nameController.text.trim().isEmpty
                ? '?'
                : _nameController.text.trim().substring(0, 1).toUpperCase(),
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          widget.user.email ?? 'Email unavailable',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),
        TextField(
          controller: _nameController,
          maxLength: 100,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Display name',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _isSaving ? null : _saveName,
          child: _isSaving
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save account settings'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _isSendingReset ? null : _sendPasswordReset,
          icon: const Icon(Icons.lock_reset),
          label: Text(
            _isSendingReset ? 'Sending…' : 'Send password reset email',
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.workspace_premium_outlined),
            title: const Text('Premium'),
            subtitle: const Text('View planned premium features'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PremiumScreen()),
            ),
          ),
        ),
        if (_errorMessage case final message?) ...[
          const SizedBox(height: 12),
          Text(message, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: _isSigningOut ? null : _signOut,
          icon: const Icon(Icons.logout),
          label: Text(_isSigningOut ? 'Signing out…' : 'Sign out'),
        ),
      ],
    );
  }
}
