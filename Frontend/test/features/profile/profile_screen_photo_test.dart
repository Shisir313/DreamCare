import 'package:derma_care/features/auth/domain/models/auth_tokens_simple.dart';
import 'package:derma_care/features/auth/domain/models/user_simple.dart';
import 'package:derma_care/features/auth/presentation/providers/auth_provider_simple.dart';
import 'package:derma_care/features/home/presentation/widgets/welcome_card.dart';
import 'package:derma_care/features/profile/presentation/screens/profile_screen.dart';
import 'package:derma_care/core/widgets/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home and profile show the user avatar', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(_TestAuth.new)],
        child: MaterialApp(
          home: Scaffold(body: WelcomeCard(user: _testUser)),
        ),
      ),
    );

    expect(find.byType(ProfileAvatar), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(_TestAuth.new)],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ProfileAvatar), findsOneWidget);
    expect(find.text('Change profile picture'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

final _testUser = User(
  id: 'user-id',
  phone: '9801234567',
  name: 'Test User',
  profilePhotoUrl: null,
  isOnboarded: true,
  createdAt: DateTime(2026),
);

class _TestAuth extends Auth {
  @override
  AuthState build() => AuthState(
    user: _testUser,
    tokens: AuthTokens(
      accessToken: 'test-access-token',
      refreshToken: 'test-refresh-token',
      expiresAt: DateTime(2030),
    ),
  );
}
