import 'package:derma_care/core/settings/app_settings_provider.dart';
import 'package:derma_care/core/storage/local_storage_service.dart';
import 'package:derma_care/features/profile/presentation/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('dark mode switch saves the preference', (tester) async {
    final container = ProviderContainer(
      overrides: [
        localStorageServiceProvider.overrideWithValue(
          LocalStorageService.inMemory(),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.ensureVisible(find.text('Dark Mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark Mode'));
    await tester.pumpAndSettle();

    expect(container.read(appSettingsProvider).darkMode, isTrue);
    expect(find.text('Dark mode coming soon'), findsNothing);
  });
}
