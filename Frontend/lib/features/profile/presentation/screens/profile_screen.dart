import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/services/profile_photo_service.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/profile_avatar.dart';
import '../../../auth/presentation/providers/auth_provider_simple.dart';

/// Displays the user's profile summary, photo upload, and navigation to account/health sections.
class ProfileScreen extends ConsumerStatefulWidget {
  /// Creates a [ProfileScreen].
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  bool _isChangingPhoto = false;

  Future<void> _changeProfilePhoto() async {
    // Guard against concurrent photo picker/upload invocations.
    if (_isChangingPhoto) return;
    setState(() => _isChangingPhoto = true);
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 85,
      );
      if (image == null || !mounted) return;

      final photoUrl = await uploadProfilePhoto(
        apiClient: ref.read(apiClientProvider),
        image: image,
      );
      ref.read(authProvider.notifier).updateProfilePhoto(photoUrl);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile picture updated')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update profile picture: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isChangingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => context.push('/profile/settings'),
          ),
        ],
      ),
      body: user == null
          ? const Center(child: Text('Not logged in'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  ProfileAvatar(
                    displayName: user.displayName,
                    photoUrl: user.profilePhotoUrl,
                    radius: 48,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    user.displayName,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    user.phone,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (user.email != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      user.email!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit),
                    label: const Text('Edit Profile'),
                    onPressed: () => context.push('/profile/edit'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    icon: _isChangingPhoto
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.photo_camera_outlined),
                    label: Text(
                      _isChangingPhoto
                          ? 'Uploading picture...'
                          : 'Change profile picture',
                    ),
                    onPressed: _isChangingPhoto ? null : _changeProfilePhoto,
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Account Section
                  const _SectionTitle(title: 'Account'),
                  _MenuTile(
                    icon: Icons.card_membership,
                    title: 'Membership',
                    subtitle: 'Manage your subscription',
                    onTap: () => context.push('/membership/plans'),
                  ),
                  _MenuTile(
                    icon: Icons.medical_information_outlined,
                    title: 'Prescriptions',
                    subtitle: 'View your prescriptions',
                    onTap: () => context.push('/prescriptions'),
                  ),
                  _MenuTile(
                    icon: Icons.event,
                    title: 'Appointments',
                    subtitle: 'Upcoming & past appointments',
                    onTap: () => context.push('/appointments'),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Health Data
                  const _SectionTitle(title: 'Health Data'),
                  _MenuTile(
                    icon: Icons.photo_library_outlined,
                    title: 'Progress Photos',
                    subtitle: 'Track your skin journey',
                    onTap: () => context.push('/progress/photos'),
                  ),
                  _MenuTile(
                    icon: Icons.edit_note,
                    title: 'Skin Journal',
                    subtitle: 'Log symptoms & conditions',
                    onTap: () => context.push('/progress/logs'),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Support
                  const _SectionTitle(title: 'Support'),
                  _MenuTile(
                    icon: Icons.help_outline,
                    title: 'Help Center',
                    onTap: () => context.push('/profile/help'),
                  ),
                  _MenuTile(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privacy Policy',
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Comming soon...'),
                        ),
                      );
                    },
                  ),
                  _MenuTile(
                    icon: Icons.description_outlined,
                    title: 'Terms of Service',
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Comming soon...'),
                        ),
                      );
                    },
                  ),
                  _MenuTile(
                    icon: Icons.info_outline,
                    title: 'About',
                    onTap: () => context.push('/profile/about'),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Logout
                  _MenuTile(
                    icon: Icons.logout,
                    title: 'Logout',
                    textColor: colorScheme.error,
                    onTap: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Logout'),
                          content: const Text(
                            'Are you sure you want to logout?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Logout'),
                            ),
                          ],
                        ),
                      );

                      if (confirm == true && context.mounted) {
                        await ref.read(authProvider.notifier).logout();
                        if (context.mounted) {
                          context.go('/login');
                        }
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // App Version
                  Text(
                    'Dreamcare v1.0.0',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.sm,
        bottom: AppSpacing.sm,
        top: AppSpacing.sm,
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

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.textColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: ListTile(
        leading: Icon(icon, color: textColor),
        title: Text(
          title,
          style: theme.textTheme.bodyLarge?.copyWith(color: textColor),
        ),
        subtitle: subtitle != null ? Text(subtitle!) : null,
        trailing: Icon(
          Icons.chevron_right,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        onTap: onTap,
      ),
    );
  }
}
