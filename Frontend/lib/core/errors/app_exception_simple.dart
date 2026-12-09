/// Simple exception classes without Freezed.
/// Base exception class for all typed application errors.
abstract class AppException implements Exception {
  const AppException(this.message);

  /// Human-readable error message.
  final String message;

  @override
  String toString() => message;
}

/// Exception thrown when a network request fails or returns an HTTP error.
class NetworkException extends AppException {
  const NetworkException(super.message, [this.statusCode]);

  /// Optional HTTP status code associated with the failure.
  final int? statusCode;
}

/// Exception thrown when the backend returns a server-side (5xx) error.
class ServerException extends AppException {
  const ServerException(super.message, [this.statusCode]);

  /// Optional HTTP status code returned by the server.
  final int? statusCode;
}

/// Exception thrown when authentication fails or the user's session has expired.
class UnauthorizedException extends AppException {
  const UnauthorizedException([super.message = 'Your session has expired. Please log in again.']);
}

/// Exception thrown when a requested resource cannot be found.
class NotFoundException extends AppException {
  const NotFoundException(super.message);
}

/// Exception thrown when client or server input validation fails.
class ValidationException extends AppException {
  const ValidationException(super.message, [this.errors]);

  /// Optional field-level validation error messages keyed by field name.
  final Map<String, String>? errors;
}

/// Exception thrown when an operation exceeds its configured timeout.
class TimeoutException extends AppException {
  const TimeoutException([super.message = 'Request timed out. Please try again.']);
}

/// Exception thrown when an error cannot be mapped to a more specific type.
class UnknownException extends AppException {
  const UnknownException([super.message = 'An unexpected error occurred. Please try again.']);
}

/// Exception thrown when required OS or feature permissions are denied.
class PermissionDeniedException extends AppException {
  const PermissionDeniedException([super.message = 'Permission denied. Please grant the required permissions.']);
}

/// Exception thrown when reading from or writing to local/secure storage fails.
class StorageException extends AppException {
  const StorageException(super.message);
}
