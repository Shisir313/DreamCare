/// Authentication tokens - simple Dart class
class AuthTokens {
  /// Creates an [AuthTokens] pair with an expiration timestamp.
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
  });

  /// Short-lived JWT access token sent in `Authorization` headers.
  final String accessToken;

  /// Long-lived token used to obtain a fresh access token.
  final String refreshToken;

  /// Timestamp when [accessToken] expires.
  final DateTime expiresAt;

  /// Check if access token is expired or about to expire (within 5 minutes)
  bool get isExpired {
    final now = DateTime.now();
    // Refresh proactively 5 minutes early to avoid mid-request 401 failures.
    const buffer = Duration(minutes: 5);
    return now.isAfter(expiresAt.subtract(buffer));
  }

  /// Time until token expires
  Duration get timeUntilExpiry {
    final now = DateTime.now();
    return expiresAt.difference(now);
  }

  /// Returns a copy of these tokens with any provided fields replaced.
  AuthTokens copyWith({
    String? accessToken,
    String? refreshToken,
    DateTime? expiresAt,
  }) {
    return AuthTokens(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      expiresAt: expiresAt ?? this.expiresAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthTokens &&
          runtimeType == other.runtimeType &&
          accessToken == other.accessToken &&
          refreshToken == other.refreshToken &&
          expiresAt == other.expiresAt;

  @override
  int get hashCode => Object.hash(accessToken, refreshToken, expiresAt);

  @override
  String toString() => 'AuthTokens(expires: $expiresAt)';
}
