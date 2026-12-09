import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/failure_simple.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/settings/app_settings_provider.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/services/notification_service.dart';
import '../../../auth/presentation/providers/auth_provider_simple.dart';

/// Manages notification, appearance, privacy/data export, and account settings.
class SettingsScreen extends ConsumerStatefulWidget {
  /// Creates a [SettingsScreen].
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isDeletingAccount = false;
  bool _isExportingData = false;

  Future<void> _savePreference(
    Future<void> Function(bool) save,
    bool value,
  ) async {
    try {
      await save(value);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save setting: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _setNotificationsEnabled(bool value) async {
    await _savePreference(
      ref.read(appSettingsProvider.notifier).setNotificationsEnabled,
      value,
    );
    if (!mounted) return;
    final settings = ref.read(appSettingsProvider);
    try {
      // Push notifications are only active when both the master toggle and push toggle are on.
      await NotificationService().setEnabled(
        settings.notificationsEnabled && settings.pushNotificationsEnabled,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Notification settings could not be applied: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _setPushNotificationsEnabled(bool value) async {
    await _savePreference(
      ref.read(appSettingsProvider.notifier).setPushNotificationsEnabled,
      value,
    );
    if (!mounted) return;
    final settings = ref.read(appSettingsProvider);
    try {
      // Push notifications are only active when both the master toggle and push toggle are on.
      await NotificationService().setEnabled(
        settings.notificationsEnabled && settings.pushNotificationsEnabled,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Notification settings could not be applied: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _showPrivacySettings() async {
    try {
      final response = await ref
          .read(apiClientProvider)
          .get<List<dynamic>>('/consent/policies/');
      if (!mounted) return;
      final policies = response.data ?? const <dynamic>[];
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Privacy & Consent'),
          content: SizedBox(
            width: double.maxFinite,
            child: policies.isEmpty
                ? const Text('There are no active privacy policies.')
                : ListView(
                    shrinkWrap: true,
                    children: policies.whereType<Map>().map((policy) {
                      final accepted = policy['is_accepted'] == true;
                      final mandatory = policy['is_mandatory'] == true;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          policy['title']?.toString() ??
                              policy['policy_type']?.toString() ??
                              'Privacy policy',
                        ),
                        subtitle: Text(
                          '${policy['summary'] ?? ''}\n'
                          'Version ${policy['version'] ?? 'unknown'} · '
                          '${mandatory ? 'Required' : 'Optional'} · '
                          '${accepted ? 'Accepted' : 'Not accepted'}',
                        ),
                        isThreeLine: true,
                        leading: Icon(
                          accepted
                              ? Icons.verified_user_outlined
                              : Icons.info_outline,
                        ),
                      );
                    }).toList(),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load privacy policies: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _showDataStorage() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Data & Storage'),
        content: const Text(
          'Export a copy of your account data or reset this device’s app preferences. '
          'Resetting preferences does not delete your account or health records.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: _isExportingData
                ? null
                : () {
                    Navigator.pop(dialogContext);
                    _exportAccountData();
                  },
            child: _isExportingData
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Export my data'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _confirmResetPreferences();
            },
            child: const Text('Reset preferences'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportAccountData() async {
    setState(() => _isExportingData = true);
    try {
      final response = await ref
          .read(apiClientProvider)
          .get<Map<String, dynamic>>('/me/export/');
      final data = response.data;
      if (data == null) {
        throw StateError('The server returned no account data.');
      }
      await Clipboard.setData(
        ClipboardData(text: const JsonEncoder.withIndent('  ').convert(data)),
      );
      // Copy formatted JSON to clipboard so users can paste or save their export.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your account data was copied to clipboard.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not export account data: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isExportingData = false);
    }
  }

  Future<void> _confirmResetPreferences() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset app preferences?'),
        content: const Text(
          'Notification preferences and appearance will return to their defaults.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(appSettingsProvider.notifier).resetPreferences();
      await NotificationService().setEnabled(true);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('App preferences reset.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not reset preferences: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _deleteAccount() async {
    final password = await showDialog<String>(
      context: context,
      builder: (context) => const _DeleteAccountDialog(),
    );
    if (password == null || !mounted) return;

    setState(() => _isDeletingAccount = true);
    final result = await ref
        .read(authProvider.notifier)
        .deleteAccount(password);

    if (!mounted) return;
    setState(() => _isDeletingAccount = false);

    switch (result) {
      case Success():
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your account has been deleted.')),
        );
        context.go('/login');
      case Error(failure: final failure):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_readableError(failure)),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
    }
  }

  String _readableError(Failure failure) {
    final details = failure.details;
    if (details != null) {
      for (final field in ['password', 'current_password']) {
        final value = details[field];
        if (value is List && value.isNotEmpty) return value.first.toString();
        if (value is String && value.isNotEmpty) return value;
      }
    }
    return failure.message;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.watch(appSettingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _SectionHeader(title: 'Notifications'),
          SwitchListTile(
            title: const Text('Enable Notifications'),
            subtitle: const Text('Receive app notifications'),
            value: settings.notificationsEnabled,
            onChanged: _setNotificationsEnabled,
          ),
          if (settings.notificationsEnabled) ...[
            SwitchListTile(
              title: const Text('Push Notifications'),
              value: settings.pushNotificationsEnabled,
              onChanged: _setPushNotificationsEnabled,
            ),
            SwitchListTile(
              title: const Text('Email Notifications'),
              value: settings.emailNotificationsEnabled,
              onChanged: (value) => _savePreference(
                ref
                    .read(appSettingsProvider.notifier)
                    .setEmailNotificationsEnabled,
                value,
              ),
            ),
            SwitchListTile(
              title: const Text('Appointment Reminders'),
              value: settings.appointmentRemindersEnabled,
              onChanged: (value) => _savePreference(
                ref
                    .read(appSettingsProvider.notifier)
                    .setAppointmentRemindersEnabled,
                value,
              ),
            ),
            SwitchListTile(
              title: const Text('Prescription Reminders'),
              value: settings.prescriptionRemindersEnabled,
              onChanged: (value) => _savePreference(
                ref
                    .read(appSettingsProvider.notifier)
                    .setPrescriptionRemindersEnabled,
                value,
              ),
            ),
          ],
          const Divider(),

          const _SectionHeader(title: 'Appearance'),
          SwitchListTile(
            title: const Text('Dark Mode'),
            subtitle: const Text('Use dark theme'),
            value: settings.darkMode,
            onChanged: (value) => _savePreference(
              ref.read(appSettingsProvider.notifier).setDarkMode,
              value,
            ),
          ),
          const Divider(),

          const _SectionHeader(title: 'Privacy'),
          ListTile(
            title: const Text('Privacy Settings'),
            subtitle: const Text('Manage your privacy preferences'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showPrivacySettings,
          ),
          ListTile(
            title: const Text('Data & Storage'),
            subtitle: const Text('Manage app data'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showDataStorage,
          ),
          const Divider(),

          const _SectionHeader(title: 'Account'),
          ListTile(
            title: const Text('Change Password'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _isDeletingAccount
                ? null
                : () => context.push('/profile/change-password'),
          ),
          ListTile(
            title: const Text('Delete Account'),
            subtitle: const Text('Permanently delete your account'),
            trailing: const Icon(Icons.chevron_right),
            textColor: theme.colorScheme.error,
            onTap: _isDeletingAccount ? null : _deleteAccount,
          ),
        ],
      ),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete Account'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'This permanently deletes your account and its data. Enter your password to confirm.',
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Current password',
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
              validator: (value) => value == null || value.isEmpty
                  ? 'Enter your current password'
                  : null,
              onFieldSubmitted: (_) => _confirm(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _confirm,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('Delete'),
        ),
      ],
    );
  }

  void _confirm() {
    if (_formKey.currentState!.validate()) {
      Navigator.pop(context, _passwordController.text);
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
