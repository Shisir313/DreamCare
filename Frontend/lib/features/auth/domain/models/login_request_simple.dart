/// Login request payload - simple Dart class
class LoginRequest {
  /// Creates a [LoginRequest] with an email/phone identifier and password.
  const LoginRequest({
    required this.phone,
    required this.password,
  });

  /// Phone number or email identifier entered at login.
  final String phone;

  /// Account password.
  final String password;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LoginRequest &&
          runtimeType == other.runtimeType &&
          phone == other.phone &&
          password == other.password;

  @override
  int get hashCode => Object.hash(phone, password);

  // Omit password from string representation to avoid leaking credentials in logs.
  @override
  String toString() => 'LoginRequest(phone: $phone)';
}

/// Register request payload - simple Dart class
class RegisterRequest {
  /// Creates a [RegisterRequest] for new account creation.
  const RegisterRequest({
    required this.phone,
    required this.name,
    required this.password,
    this.email,
  });

  /// User's primary phone number.
  final String phone;

  /// User's full display name.
  final String name;

  /// Chosen account password.
  final String password;

  /// Optional email address.
  final String? email;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RegisterRequest &&
          runtimeType == other.runtimeType &&
          phone == other.phone &&
          name == other.name &&
          password == other.password &&
          email == other.email;

  @override
  int get hashCode => Object.hash(phone, name, password, email);

  // Omit password from string representation to avoid leaking credentials in logs.
  @override
  String toString() => 'RegisterRequest(phone: $phone, name: $name)';
}
