class ApiException implements Exception {
  final String message;
  final String? code;
  final int? statusCode;
  final dynamic details;

  ApiException({
    required this.message,
    this.code,
    this.statusCode,
    this.details,
  });

  bool get isSessionExpired => statusCode == 401 || code == 'UNAUTHORIZED' || code == 'TOKEN_EXPIRED';
  bool get isForbidden => statusCode == 403 || code == 'FORBIDDEN' || code == 'FORBIDDEN_ROLE';
  bool get isRateLimited => statusCode == 429 || code == 'RATE_LIMITED';
  bool get isServerUnavailable => statusCode == 503 || statusCode == 502 || code == 'SERVER_UNAVAILABLE';
  bool get isServerError => statusCode != null && statusCode! >= 500 && statusCode! < 600;
  bool get isTimeout => statusCode == 408 || code == 'TIMEOUT';
  bool get isNetworkError => code == 'NETWORK_ERROR' || code == 'CONNECTION_REFUSED';

  String get userFriendlyMessage {
    final hasCleanMessage = message.isNotEmpty &&
        !message.contains('ApiException') &&
        !message.contains('{') &&
        !message.startsWith('Request failed with status');

    if (isSessionExpired) {
      return 'Your session has expired. Please sign in again.';
    }
    if (isRateLimited) {
      return 'Too many requests. Please slow down and try again shortly.';
    }
    if (isServerUnavailable) {
      return 'Unable to connect to the server right now. Please try again shortly.';
    }
    if (isTimeout) {
      return 'The request timed out. Please check your internet connection and try again.';
    }
    if (isNetworkError) {
      return 'Unable to connect to the server. Please check your internet connection.';
    }
    if (isServerError) {
      return 'Something went wrong on our end. Please try again shortly.';
    }
    if (isForbidden) {
      return hasCleanMessage
          ? message
          : 'You do not have permission to perform this action.';
    }
    if (hasCleanMessage) {
      return message;
    }
    return 'Unable to complete your request. Please try again.';
  }

  @override
  String toString() => userFriendlyMessage;

  String toDebugString() =>
      'ApiException(code: $code, message: $message, status: $statusCode)';
}
