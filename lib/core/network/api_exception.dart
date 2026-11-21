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
    if (isSessionExpired) {
      return 'Your session has expired. Please sign in again.';
    }
    if (isForbidden) {
      return 'Access restricted. You do not have permission to view this resource.';
    }
    if (isRateLimited) {
      return 'Too many requests. Please slow down and try again shortly.';
    }
    if (isServerUnavailable) {
      return 'Backend server is currently unavailable. Please verify the Flask server is running.';
    }
    if (isServerError) {
      return 'Internal server error ($statusCode). Please try again or contact support.';
    }
    if (isTimeout) {
      return 'The request timed out. Please check your network and try again.';
    }
    if (isNetworkError) {
      return 'Unable to connect to the server. Please verify your internet connection.';
    }
    if (message.isNotEmpty && !message.contains('ApiException') && !message.contains('{')) {
      return message;
    }
    return 'Unable to process request. Please try again.';
  }

  @override
  String toString() => 'ApiException(code: $code, message: $message, status: $statusCode)';
}
