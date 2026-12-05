import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/providers/auth_provider_simple.dart';
import '../utils/constants.dart';

class ProfileAvatar extends ConsumerWidget {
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

    if (profilePhotoUrl == null ||
        profilePhotoUrl.isEmpty ||
        accessToken == null) {
      return fallback;
    }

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
          errorBuilder: (context, error, stackTrace) => fallback,
        ),
      ),
    );
  }
}
