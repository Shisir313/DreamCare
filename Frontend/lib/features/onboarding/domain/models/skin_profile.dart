/// Skin profile captured during onboarding.
class SkinProfile {
  /// Creates a [SkinProfile] with the user's skin type, concerns, and goals.
  const SkinProfile({
    required this.skinType,
    required this.concerns,
    required this.goals,
  });

  /// Primary skin type classification.
  final SkinType skinType;

  /// Selected skin concerns to address.
  final List<SkinConcern> concerns;

  /// Selected skincare goals.
  final List<SkinGoal> goals;

  /// Returns a copy of this profile with the given fields updated.
  SkinProfile copyWith({
    SkinType? skinType,
    List<SkinConcern>? concerns,
    List<SkinGoal>? goals,
  }) {
    return SkinProfile(
      skinType: skinType ?? this.skinType,
      concerns: concerns ?? this.concerns,
      goals: goals ?? this.goals,
    );
  }
}

/// Primary skin type classifications.
enum SkinType {
  dry('Dry', 'Tight, flaky, or rough texture'),
  oily('Oily', 'Shiny, large pores, prone to breakouts'),
  combination('Combination', 'Oily T-zone, dry cheeks'),
  normal('Normal', 'Balanced, neither too dry nor oily'),
  sensitive('Sensitive', 'Easily irritated, reactive');

  const SkinType(this.label, this.description);

  /// Short display label for selection chips.
  final String label;

  /// Brief description of the skin type characteristics.
  final String description;
}

/// Common skin concerns selectable during onboarding.
enum SkinConcern {
  acne('Acne', 'Pimples, blackheads, whiteheads'),
  darkSpots('Dark Spots', 'Hyperpigmentation, uneven tone'),
  wrinkles('Wrinkles', 'Fine lines, aging signs'),
  redness('Redness', 'Inflammation, rosacea'),
  dryness('Dryness', 'Flaky, dehydrated skin'),
  oiliness('Oiliness', 'Excess sebum, shine'),
  largePores('Large Pores', 'Visible, enlarged pores'),
  dullness('Dullness', 'Lack of radiance, tired-looking');

  const SkinConcern(this.label, this.description);

  /// Short display label for selection chips.
  final String label;

  /// Brief description of the concern.
  final String description;
}

/// Skincare goals selectable during onboarding.
enum SkinGoal {
  clearSkin('Clear Skin', 'Reduce breakouts and blemishes'),
  evenTone('Even Tone', 'Fade dark spots, brighten'),
  antiAging('Anti-Aging', 'Reduce wrinkles, firm skin'),
  hydration('Hydration', 'Moisturize and plump'),
  oilControl('Oil Control', 'Mattify and reduce shine'),
  sensitivity('Sensitivity', 'Calm and soothe irritation'),
  brightening('Brightening', 'Enhance radiance and glow');

  const SkinGoal(this.label, this.description);

  /// Short display label for selection chips.
  final String label;

  /// Brief description of the goal.
  final String description;
}
