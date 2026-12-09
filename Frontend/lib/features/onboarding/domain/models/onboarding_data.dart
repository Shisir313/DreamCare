import 'skin_profile.dart';
import 'lifestyle_profile.dart';
import 'hydration_profile.dart';

/// Known allergy options selectable during medical history onboarding.
enum Allergy {
  fragrance,
  latex,
  nickel,
  lanolin,
  parabens,
  sulfa,
  none;

  /// Human-readable name shown in the UI and sent in the allergy payload.
  String get displayName {
    switch (this) {
      case Allergy.fragrance:
        return 'Fragrance';
      case Allergy.latex:
        return 'Latex';
      case Allergy.nickel:
        return 'Nickel';
      case Allergy.lanolin:
        return 'Lanolin';
      case Allergy.parabens:
        return 'Parabens';
      case Allergy.sulfa:
        return 'Sulfa drugs';
      case Allergy.none:
        return 'None';
    }
  }
}

/// Pre-existing skin conditions selectable during medical history onboarding.
enum SkinCondition {
  eczema,
  psoriasis,
  rosacea,
  dermatitis,
  vitiligo,
  melasma,
  none;

  /// Human-readable name shown in selection chips.
  String get displayName {
    switch (this) {
      case SkinCondition.eczema:
        return 'Eczema';
      case SkinCondition.psoriasis:
        return 'Psoriasis';
      case SkinCondition.rosacea:
        return 'Rosacea';
      case SkinCondition.dermatitis:
        return 'Dermatitis';
      case SkinCondition.vitiligo:
        return 'Vitiligo';
      case SkinCondition.melasma:
        return 'Melasma';
      case SkinCondition.none:
        return 'None';
    }
  }
}

/// Medical history information collected at the end of onboarding.
class MedicalHistory {
  /// Creates a [MedicalHistory] record with optional allergies, conditions, and notes.
  const MedicalHistory({
    this.allergies = const [],
    this.skinConditions = const [],
    this.currentMedications,
    this.isPregnant = false,
    this.isBreastfeeding = false,
    this.additionalNotes,
  });

  /// Selected ingredient or material allergies.
  final List<Allergy> allergies;

  /// Selected pre-existing dermatological conditions.
  final List<SkinCondition> skinConditions;

  /// Free-text list of medications the user is currently taking.
  final String? currentMedications;

  /// Whether the user indicated they are currently pregnant.
  final bool isPregnant;

  /// Whether the user indicated they are currently breastfeeding.
  final bool isBreastfeeding;

  /// Optional extra medical context provided by the user.
  final String? additionalNotes;

  /// Returns a copy of this medical history with the given fields updated.
  MedicalHistory copyWith({
    List<Allergy>? allergies,
    List<SkinCondition>? skinConditions,
    String? currentMedications,
    bool? isPregnant,
    bool? isBreastfeeding,
    String? additionalNotes,
  }) {
    return MedicalHistory(
      allergies: allergies ?? this.allergies,
      skinConditions: skinConditions ?? this.skinConditions,
      currentMedications: currentMedications ?? this.currentMedications,
      isPregnant: isPregnant ?? this.isPregnant,
      isBreastfeeding: isBreastfeeding ?? this.isBreastfeeding,
      additionalNotes: additionalNotes ?? this.additionalNotes,
    );
  }
}

/// Aggregated state across all steps of the legacy onboarding flow.
class OnboardingData {
  /// Creates an [OnboardingData] snapshot of the user's onboarding progress.
  const OnboardingData({
    this.skinProfile,
    this.lifestyleProfile,
    this.hydrationProfile,
    this.medicalHistory,
    this.privacyConsentGiven = false,
  });

  /// Skin type, concerns, and goals from step 1.
  final SkinProfile? skinProfile;

  /// Sleep, stress, and activity details from step 2.
  final LifestyleProfile? lifestyleProfile;

  /// Daily water goal and reminder preference from step 3.
  final HydrationProfile? hydrationProfile;

  /// Allergies, conditions, and medication notes from step 4.
  final MedicalHistory? medicalHistory;

  /// Whether the user has accepted the privacy consent prompt.
  final bool privacyConsentGiven;

  /// Returns `true` when all required onboarding sections and consent are filled.
  bool get isComplete =>
      skinProfile != null &&
      lifestyleProfile != null &&
      hydrationProfile != null &&
      medicalHistory != null &&
      privacyConsentGiven;

  /// Returns a copy of this onboarding state with the given fields updated.
  OnboardingData copyWith({
    SkinProfile? skinProfile,
    LifestyleProfile? lifestyleProfile,
    HydrationProfile? hydrationProfile,
    MedicalHistory? medicalHistory,
    bool? privacyConsentGiven,
  }) {
    return OnboardingData(
      skinProfile: skinProfile ?? this.skinProfile,
      lifestyleProfile: lifestyleProfile ?? this.lifestyleProfile,
      hydrationProfile: hydrationProfile ?? this.hydrationProfile,
      medicalHistory: medicalHistory ?? this.medicalHistory,
      privacyConsentGiven: privacyConsentGiven ?? this.privacyConsentGiven,
    );
  }
}
