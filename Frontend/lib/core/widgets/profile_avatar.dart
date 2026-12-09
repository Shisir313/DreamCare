import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/providers/auth_provider_simple.dart';
import '../utils/constants.dart';

/// Displays a circular user avatar from [photoUrl] with an initials fallback.
class ProfileAvatar extends ConsumerWidget {
  /// Creates a [ProfileAvatar] for [displayName] with the given [radius].
  const ProfileAvatar({
    required this.displayName,
    required this.radius,
    this.photoUrl,
    super.key,
  });

  final String displayName;
  final String? photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profilePhotoUrl = photoUrl;
    // Watch only the access token to avoid rebuilding on unrelated auth state changes.
    final accessToken = ref.watch(
      authProvider.select((authState) => authState.tokens?.accessToken),
    );
    final initials = displayName.trim();
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: Text(
        initials.isEmpty ? 'U' : initials[0].toUpperCase(),
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );

    // Fall back to initials when no photo URL or auth token is available for protected media.
    if (profilePhotoUrl == null ||
        profilePhotoUrl.isEmpty ||
        accessToken == null) {
      return fallback;
    }

    // Resolve relative backend photo paths against the API base URL.
    final resolvedUrl = Uri.parse(ApiConstants.baseUrl)
        .resolve(profilePhotoUrl);
    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: ClipOval(
        child: Image.network(
          resolvedUrl.toString(),
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          headers: {'Authorization': 'Bearer $accessToken'},
          // Gracefully fall back to initials if image download or authorization fails.
          errorBuilder: (context, error, stackTrace) => fallback,
        ),
      ),
    );
  }
}
