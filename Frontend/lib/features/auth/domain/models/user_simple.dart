/// User model - simple Dart class without Freezed
class User {
  /// Creates an immutable [User] profile instance.
  const User({
    required this.id,
    required this.phone,
    required this.name,
    this.role = 'patient',
    this.email,
    this.dateOfBirth,
    this.profilePhotoUrl,
    required this.isOnboarded,
    required this.createdAt,
    this.updatedAt,
  });

  /// Unique backend user identifier.
  final String id;

  /// User's phone number.
  final String phone;

  /// User's full name.
  final String name;

  /// Account role (e.g., `'patient'` or `'dermatologist'`).
  final String role;

  /// Optional email address.
  final String? email;

  /// Optional date of birth used to compute [age].
  final DateTime? dateOfBirth;

  /// Optional URL to the user's avatar image.
  final String? profilePhotoUrl;

  /// Whether the user has finished the onboarding flow.
  final bool isOnboarded;

  /// Timestamp when the user profile was created or loaded.
  final DateTime createdAt;

  /// Timestamp of the most recent profile update, if any.
  final DateTime? updatedAt;

  /// Whether this account belongs to a dermatologist user.
  bool get isDoctor => role == 'dermatologist';

  /// Display name or fallback
  String get displayName => name.isNotEmpty ? name : phone;

  /// Check if user has completed profile
  bool get hasCompleteProfile => email != null && dateOfBirth != null;

  /// User age if date of birth is set
  int? get age {
    if (dateOfBirth == null) return null;
    final now = DateTime.now();
    var age = now.year - dateOfBirth!.year;
    // Subtract one year if this year's birthday has not occurred yet.
    if (now.month < dateOfBirth!.month ||
        (now.month == dateOfBirth!.month && now.day < dateOfBirth!.day)) {
      age--;
    }
    return age;
  }

  /// Copy with method for immutability
  User copyWith({
    String? id,
    String? phone,
    String? name,
    String? role,
    String? email,
    DateTime? dateOfBirth,
    String? profilePhotoUrl,
    bool? isOnboarded,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return User(
      id: id ?? this.id,
      phone: phone ?? this.phone,
      name: name ?? this.name,
      role: role ?? this.role,
      email: email ?? this.email,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      isOnboarded: isOnboarded ?? this.isOnboarded,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is User &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          phone == other.phone &&
          name == other.name &&
          email == other.email &&
          dateOfBirth == other.dateOfBirth &&
          profilePhotoUrl == other.profilePhotoUrl &&
          isOnboarded == other.isOnboarded &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        id,
        phone,
        name,
        email,
        dateOfBirth,
        profilePhotoUrl,
        isOnboarded,
        createdAt,
        updatedAt,
      );

  @override
  String toString() => 'User(id: $id, name: $name, phone: $phone)';
}
