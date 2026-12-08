import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_widgets.dart';
import '../../auth/presentation/auth_error_message.dart';
import '../../auth/providers/auth_providers.dart';
import '../../premium/presentation/premium_screen.dart';
import '../../settings/providers/appearance_settings_providers.dart';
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
        error: (error, stackTrace) => AppEmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load account settings',
          description: error.toString(),
          action: FilledButton.icon(
            onPressed: () =>
                ref.invalidate(accountDisplayNameProvider(user.uid)),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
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
  bool _isSavingTheme = false;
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

  Future<void> _saveThemeMode(ThemeMode themeMode) async {
    setState(() {
      _isSavingTheme = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(appearanceSettingsRepositoryProvider)
          .saveThemeMode(widget.user.uid, themeMode);
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage =
              error.message ?? 'Appearance settings could not be saved.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingTheme = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appearanceSettings = ref.watch(
      appearanceThemeModeProvider(widget.user.uid),
    );
    final themeMode = appearanceSettings.asData?.value ?? ThemeMode.system;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Row(
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: Center(
                child: _nameController.text.trim().isEmpty
                    ? Icon(
                        Icons.person_outline_rounded,
                        color: theme.colorScheme.primary,
                        size: 28,
                      )
                    : Text(
                        _nameController.text
                            .trim()
                            .substring(0, 1)
                            .toUpperCase(),
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _nameController.text.trim().isEmpty
                        ? 'Account'
                        : _nameController.text.trim(),
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.user.email ?? 'Email unavailable',
                    style: theme.textTheme.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        const AppSectionHeading(
          title: 'Profile',
          description: 'Account display name.',
        ),
        const SizedBox(height: 12),
        AppPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nameController,
                maxLength: 100,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  prefixIcon: Icon(Icons.person_outline),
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
                    : const Text('Save name'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const AppSectionHeading(
          title: 'Appearance',
          description: 'Select the application color theme.',
        ),
        const SizedBox(height: 12),
        AppPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Theme mode'),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<ThemeMode>(
                    value: themeMode,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text('System default'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text('Light'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text('Dark'),
                      ),
                    ],
                    onChanged: _isSavingTheme
                        ? null
                        : (value) {
                            if (value != null) {
                              unawaited(_saveThemeMode(value));
                            }
                          },
                  ),
                ),
              ),
              if (_isSavingTheme) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              if (appearanceSettings.hasError) ...[
                const SizedBox(height: 12),
                Text(
                  'Appearance settings could not be loaded: '
                  '${appearanceSettings.error}',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _isSendingReset ? null : _sendPasswordReset,
          icon: const Icon(Icons.lock_reset),
          label: Text(
            _isSendingReset ? 'Sending…' : 'Send password reset email',
          ),
        ),
        const SizedBox(height: 12),
        AppPanel(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(
              Icons.workspace_premium_outlined,
              color: theme.colorScheme.primary,
            ),
            title: const Text('Premium'),
            subtitle: const Text('Planned premium features'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PremiumScreen()),
            ),
          ),
        ),
        if (_errorMessage case final message?) ...[
          const SizedBox(height: 12),
          AppPanel(
            child: Text(
              message,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        ],
        const SizedBox(height: 20),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
          onPressed: _isSigningOut ? null : _signOut,
          icon: const Icon(Icons.logout_rounded),
          label: Text(_isSigningOut ? 'Signing out…' : 'Sign out'),
        ),
      ],
    );
  }
}
