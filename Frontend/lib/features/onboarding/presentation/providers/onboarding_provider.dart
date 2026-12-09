import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../auth/presentation/providers/auth_provider_simple.dart';
import '../../domain/models/hydration_profile.dart';
import '../../domain/models/lifestyle_profile.dart';
import '../../domain/models/onboarding_data.dart';
import '../../domain/models/skin_profile.dart';

part 'onboarding_provider.g.dart';

/// Manages multi-step onboarding state across screens.
///
/// Kept alive so partial selections survive route transitions between steps.
@Riverpod(keepAlive: true)
class Onboarding extends _$Onboarding {
  @override
  OnboardingData build() => const OnboardingData();

  /// Stores the user's [SkinProfile] selection from step 1.
  void updateSkinProfile(SkinProfile profile) {
    state = state.copyWith(skinProfile: profile);
  }

  /// Stores the user's [LifestyleProfile] selection from step 2.
  void updateLifestyleProfile(LifestyleProfile profile) {
    state = state.copyWith(lifestyleProfile: profile);
  }

  /// Stores the user's [HydrationProfile] selection from step 3.
  void updateHydrationProfile(HydrationProfile profile) {
    state = state.copyWith(hydrationProfile: profile);
  }

  /// Stores the user's [MedicalHistory] selection from step 4.
  void updateMedicalHistory(MedicalHistory history) {
    state = state.copyWith(medicalHistory: history);
  }

  /// Marks privacy consent as accepted in the in-memory onboarding state.
  void givePrivacyConsent() {
    state = state.copyWith(privacyConsentGiven: true);
  }

  /// Persists all collected onboarding data to the backend and marks local onboarding complete.
  ///
  /// Throws a [StateError] if any required prior step is missing.
  Future<void> complete(MedicalHistory medicalHistory) async {
    final skinProfile = state.skinProfile;
    final lifestyleProfile = state.lifestyleProfile;
    final hydrationProfile = state.hydrationProfile;
    if (skinProfile == null ||
        lifestyleProfile == null ||
        hydrationProfile == null) {
      throw StateError('Complete each onboarding step before continuing.');
    }

    final api = ref.read(apiClientProvider);
    // Exclude sentinel 'none' selections; backend expects enum names for conditions
    // and human-readable labels for allergies.
    await api.patch(
      '/profile/skin/',
      data: {
        'skin_type': skinProfile.skinType.name,
        'concerns': skinProfile.concerns
            .map((concern) => concern.name)
            .toList(),
        'goals': skinProfile.goals.map((goal) => goal.name).toList(),
        'conditions': medicalHistory.skinConditions
            .where((condition) => condition.name != 'none')
            .map((condition) => condition.name)
            .toList(),
        'allergies': medicalHistory.allergies
            .where((allergy) => allergy.name != 'none')
            .map((allergy) => allergy.displayName)
            .toList(),
        'current_medications': medicalHistory.currentMedications ?? '',
        'is_pregnant': medicalHistory.isPregnant,
        'is_breastfeeding': medicalHistory.isBreastfeeding,
        'additional_notes': medicalHistory.additionalNotes ?? '',
      },
    );
    await api.patch(
      '/profile/lifestyle/',
      data: {
        'sleep_hours': lifestyleProfile.sleepHours,
        'stress_level': lifestyleProfile.stressLevel.name,
        'activity_level': lifestyleProfile.activityLevel.name,
      },
    );
    await api.put(
      '/hydration/goal/',
      data: {'daily_goal_glasses': hydrationProfile.glassesPerDay},
    );
    await api.put(
      '/routines/reminders/',
      data: {'water_reminders_enabled': hydrationProfile.remindersEnabled},
    );

    // Save onboarding completion to local storage
    final localStorage = ref.read(localStorageServiceProvider);
    await localStorage.setOnboardingComplete(true);
    ref.read(authProvider.notifier).markOnboarded();

    // Save privacy consent
    await localStorage.setPrivacyConsent(
      given: true,
      timestamp: DateTime.now(),
    );

    // Reset in-memory draft state now that the backend and local flags are saved.
    state = const OnboardingData();
  }

  /// Marks onboarding complete locally and clears draft state from the completion screen.
  Future<void> completeOnboarding() async {
    final localStorage = ref.read(localStorageServiceProvider);
    await localStorage.setOnboardingComplete(true);
    ref.read(authProvider.notifier).markOnboarded();
    state = const OnboardingData();
  }

  /// Resets in-memory onboarding draft state (primarily for tests).
  void reset() {
    state = const OnboardingData();
  }
}

/// Tracks the active 0-based step index (0..5) for onboarding flows.
@riverpod
class OnboardingStep extends _$OnboardingStep {
  @override
  int build() => 0;

  /// Advances to the next step if not already at the final step.
  void nextStep() {
    if (state < 5) {
      state = state + 1;
    }
  }

  /// Returns to the previous step if not already at the first step.
  void previousStep() {
    if (state > 0) {
      state = state - 1;
    }
  }

  /// Jumps directly to [step] when within the valid `0..5` range.
  void goToStep(int step) {
    if (step >= 0 && step <= 5) {
      state = step;
    }
  }

  /// Resets the step index back to `0`.
  void reset() {
    state = 0;
  }
}
