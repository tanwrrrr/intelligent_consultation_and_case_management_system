import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import 'api_exception.dart';
import 'backend_discovery_service.dart';

class ApiClient {
  static const Duration _timeout = Duration(seconds: 15);
  final http.Client _client;
  String? _authToken;

  /// Hook for refreshing the Firebase ID Token when an API call gets 401 Unauthorized.
  Future<String?> Function()? onRefreshToken;

  /// Hook for handling confirmed session expiration (redirect to /login).
  void Function(String reason)? onSessionExpired;

  bool _isHandlingSessionExpiry = false;

  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  /// Attempts silent backend discovery on connection failure. Returns true if a working IP was found.
  Future<bool> _handleConnectionFailure(bool isRetry) async {
    if (isRetry || !ApiConstants.usesLocalDiscovery) return false;
    try {
      final newIp = await BackendDiscoveryService.probeOrDiscover(force: true);
      return newIp != null;
    } catch (_) {
      return false;
    }
  }

  void setAuthToken(String? token) {
    _authToken = token;
  }

  String? get authToken => _authToken;

  Map<String, String> _buildHeaders({Map<String, String>? extraHeaders}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (_authToken != null && _authToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    if (extraHeaders != null) {
      headers.addAll(extraHeaders);
    }
    return headers;
  }

  Uri _buildUri(String path, [Map<String, dynamic>? queryParameters]) {
    final base = ApiConstants.baseUrl;
    final String fullUrl;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      fullUrl = path;
    } else if (path.startsWith('/api/')) {
      // Prevent duplicate '/api/api/...' when base ends in '/api' and path starts with '/api/'
      final root = base.endsWith('/api') ? base.substring(0, base.length - 4) : base;
      fullUrl = '$root$path';
    } else {
      fullUrl = '$base$path';
    }
    final uri = Uri.parse(fullUrl);
    
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    
    final queryMap = <String, String>{};
    queryParameters.forEach((key, value) {
      if (value != null) {
        queryMap[key] = value.toString();
      }
    });
    return uri.replace(queryParameters: queryMap);
  }

  Future<dynamic> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    Map<String, String>? headers,
    bool isRetry = false,
  }) async {
    try {
      final uri = _buildUri(endpoint, queryParams);
      final response = await _client
          .get(uri, headers: _buildHeaders(extraHeaders: headers))
          .timeout(_timeout);
      return await _processResponse(
        response,
        onRetry: () => get(endpoint, queryParams: queryParams, headers: headers, isRetry: true),
        isRetry: isRetry,
      );
    } on TimeoutException {
      if (await _handleConnectionFailure(isRetry)) {
        return get(endpoint, queryParams: queryParams, headers: headers, isRetry: true);
      }
      throw ApiException(
        message: 'Request timed out. Please try again.',
        code: 'TIMEOUT',
        statusCode: 408,
      );
    } on SocketException {
      if (await _handleConnectionFailure(isRetry)) {
        return get(endpoint, queryParams: queryParams, headers: headers, isRetry: true);
      }
      throw ApiException(
        message: 'Unable to connect to the server. Please check your internet connection and try again.',
        code: 'SERVER_UNAVAILABLE',
        statusCode: 503,
      );
    } catch (e) {
      if (e is ApiException) rethrow;
      final msg = e.toString().toLowerCase();
      if (msg.contains('xmlhttprequest') ||
          msg.contains('clientexception') ||
          msg.contains('connection refused') ||
          msg.contains('failed to connect')) {
        if (await _handleConnectionFailure(isRetry)) {
          return get(endpoint, queryParams: queryParams, headers: headers, isRetry: true);
        }
        throw ApiException(
          message: 'Unable to connect to the server. Please check your internet connection and try again.',
          code: 'SERVER_UNAVAILABLE',
          statusCode: 503,
        );
      }
      throw ApiException(
        message: 'Network error occurred. Please check your connection.',
        code: 'NETWORK_ERROR',
      );
    }
  }

  /// Downloads binary content (e.g. images, .pdf, .xlsx, .csv) and returns raw bytes.
  /// Supports automatic 401 Firebase token refresh and retry once.
  Future<List<int>> getBytes(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool isRetry = false,
  }) async {
    try {
      final uri = _buildUri(endpoint, queryParams);
      final headers = <String, String>{
        'Accept': '*/*',
      };
      if (_authToken != null && _authToken!.isNotEmpty) {
        headers['Authorization'] = 'Bearer $_authToken';
      }

      final response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return response.bodyBytes;
      }

      if (response.statusCode == 401 && !isRetry && onRefreshToken != null) {
        try {
          final freshToken = await onRefreshToken!();
          if (freshToken != null && freshToken.isNotEmpty) {
            setAuthToken(freshToken);
            return await getBytes(endpoint, queryParams: queryParams, isRetry: true);
          }
        } catch (refreshErr) {
          debugPrint('[ApiClient] getBytes token refresh failed: $refreshErr');
        }
      }

      throw ApiException(
        message: response.statusCode == 404
            ? 'Attachment not found on server.'
            : response.statusCode == 403
                ? 'You do not have permission to access this file.'
                : response.statusCode == 401
                    ? 'Session expired. Please sign in again.'
                    : 'Unable to download the file. Please try again.',
        code: response.statusCode == 404
            ? 'NOT_FOUND'
            : response.statusCode == 403
                ? 'FORBIDDEN'
                : response.statusCode == 401
                    ? 'UNAUTHORIZED'
                    : 'DOWNLOAD_ERROR',
        statusCode: response.statusCode,
      );
    } on TimeoutException {
      if (await _handleConnectionFailure(isRetry)) {
        return getBytes(endpoint, queryParams: queryParams, isRetry: true);
      }
      throw ApiException(
        message: 'File request timed out. Please try again.',
        code: 'TIMEOUT',
        statusCode: 408,
      );
    } on SocketException {
      if (await _handleConnectionFailure(isRetry)) {
        return getBytes(endpoint, queryParams: queryParams, isRetry: true);
      }
      throw ApiException(
        message: 'Unable to connect to the server. Please check your internet connection.',
        code: 'SERVER_UNAVAILABLE',
        statusCode: 503,
      );
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(
        message: 'Unable to download the file. Please try again.',
        code: 'DOWNLOAD_ERROR',
      );
    }
  }

  /// Sends a POST request and returns raw binary response bytes (e.g. generated .xlsx).
  Future<List<int>> postBytes(
    String endpoint, {
    dynamic body,
    Map<String, dynamic>? queryParams,
  }) async {
    final uri = _buildUri(endpoint, queryParams);
    final response = await _client
        .post(
          uri,
          headers: _buildHeaders(extraHeaders: {'Content-Type': 'application/json'}),
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode == 200) {
      return response.bodyBytes;
    }
    throw ApiException(
      message: 'Unable to export the file. Please try again.',
      code: 'DOWNLOAD_ERROR',
      statusCode: response.statusCode,
    );
  }

  Future<dynamic> post(
    String endpoint, {
    dynamic body,
    Map<String, String>? headers,
    bool isRetry = false,
  }) async {
    try {
      final uri = _buildUri(endpoint);
      final response = await _client
          .post(
            uri,
            headers: _buildHeaders(extraHeaders: headers),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(_timeout);
      return await _processResponse(
        response,
        onRetry: () => post(endpoint, body: body, headers: headers, isRetry: true),
        isRetry: isRetry,
      );
    } on TimeoutException {
      if (await _handleConnectionFailure(isRetry)) {
        return post(endpoint, body: body, headers: headers, isRetry: true);
      }
      throw ApiException(
        message: 'Request timed out. Please try again.',
        code: 'TIMEOUT',
        statusCode: 408,
      );
    } on SocketException {
      if (await _handleConnectionFailure(isRetry)) {
        return post(endpoint, body: body, headers: headers, isRetry: true);
      }
      throw ApiException(
        message: 'Unable to connect to the server. Please check your internet connection and try again.',
        code: 'SERVER_UNAVAILABLE',
        statusCode: 503,
      );
    } catch (e) {
      if (e is ApiException) rethrow;
      final msg = e.toString().toLowerCase();
      if (msg.contains('xmlhttprequest') ||
          msg.contains('clientexception') ||
          msg.contains('connection refused') ||
          msg.contains('failed to connect')) {
        if (await _handleConnectionFailure(isRetry)) {
          return post(endpoint, body: body, headers: headers, isRetry: true);
        }
        throw ApiException(
          message: 'Unable to connect to the server. Please check your internet connection and try again.',
          code: 'SERVER_UNAVAILABLE',
          statusCode: 503,
        );
      }
      throw ApiException(
        message: 'Network error occurred. Please check your connection.',
        code: 'NETWORK_ERROR',
      );
    }
  }

  Future<dynamic> put(
    String endpoint, {
    dynamic body,
    Map<String, String>? headers,
    bool isRetry = false,
  }) async {
    try {
      final uri = _buildUri(endpoint);
      final response = await _client
          .put(
            uri,
            headers: _buildHeaders(extraHeaders: headers),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(_timeout);
      return await _processResponse(
        response,
        onRetry: () => put(endpoint, body: body, headers: headers, isRetry: true),
        isRetry: isRetry,
      );
    } on TimeoutException {
      if (await _handleConnectionFailure(isRetry)) {
        return put(endpoint, body: body, headers: headers, isRetry: true);
      }
      throw ApiException(
        message: 'Request timed out. Please try again.',
        code: 'TIMEOUT',
        statusCode: 408,
      );
    } on SocketException {
      if (await _handleConnectionFailure(isRetry)) {
        return put(endpoint, body: body, headers: headers, isRetry: true);
      }
      throw ApiException(
        message: 'Unable to connect to the server. Please check your internet connection and try again.',
        code: 'SERVER_UNAVAILABLE',
        statusCode: 503,
      );
    } catch (e) {
      if (e is ApiException) rethrow;
      final msg = e.toString().toLowerCase();
      if (msg.contains('xmlhttprequest') ||
          msg.contains('clientexception') ||
          msg.contains('connection refused') ||
          msg.contains('failed to connect')) {
        if (await _handleConnectionFailure(isRetry)) {
          return put(endpoint, body: body, headers: headers, isRetry: true);
        }
        throw ApiException(
          message: 'Unable to connect to the server. Please check your internet connection and try again.',
          code: 'SERVER_UNAVAILABLE',
          statusCode: 503,
        );
      }
      throw ApiException(
        message: 'Network error occurred. Please check your connection.',
        code: 'NETWORK_ERROR',
      );
    }
  }

  Future<dynamic> patch(
    String endpoint, {
    dynamic body,
    Map<String, String>? headers,
    bool isRetry = false,
  }) async {
    try {
      final uri = _buildUri(endpoint);
      final response = await _client
          .patch(
            uri,
            headers: _buildHeaders(extraHeaders: headers),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(_timeout);
      return await _processResponse(
        response,
        onRetry: () => patch(endpoint, body: body, headers: headers, isRetry: true),
        isRetry: isRetry,
      );
    } on TimeoutException {
      if (await _handleConnectionFailure(isRetry)) {
        return patch(endpoint, body: body, headers: headers, isRetry: true);
      }
      throw ApiException(
        message: 'Request timed out. Please try again.',
        code: 'TIMEOUT',
        statusCode: 408,
      );
    } on SocketException {
      if (await _handleConnectionFailure(isRetry)) {
        return patch(endpoint, body: body, headers: headers, isRetry: true);
      }
      throw ApiException(
        message: 'Unable to connect to the server. Please check your internet connection and try again.',
        code: 'SERVER_UNAVAILABLE',
        statusCode: 503,
      );
    } catch (e) {
      if (e is ApiException) rethrow;
      final msg = e.toString().toLowerCase();
      if (msg.contains('xmlhttprequest') ||
          msg.contains('clientexception') ||
          msg.contains('connection refused') ||
          msg.contains('failed to connect')) {
        if (await _handleConnectionFailure(isRetry)) {
          return patch(endpoint, body: body, headers: headers, isRetry: true);
        }
        throw ApiException(
          message: 'Unable to connect to the server. Please check your internet connection and try again.',
          code: 'SERVER_UNAVAILABLE',
          statusCode: 503,
        );
      }
      throw ApiException(
        message: 'Network error occurred. Please check your connection.',
        code: 'NETWORK_ERROR',
      );
    }
  }

  Future<dynamic> delete(
    String endpoint, {
    Map<String, String>? headers,
    bool isRetry = false,
  }) async {
    try {
      final uri = _buildUri(endpoint);
      final response = await _client
          .delete(uri, headers: _buildHeaders(extraHeaders: headers))
          .timeout(_timeout);
      return await _processResponse(
        response,
        onRetry: () => delete(endpoint, headers: headers, isRetry: true),
        isRetry: isRetry,
      );
    } on TimeoutException {
      if (await _handleConnectionFailure(isRetry)) {
        return delete(endpoint, headers: headers, isRetry: true);
      }
      throw ApiException(
        message: 'Request timed out. Please try again.',
        code: 'TIMEOUT',
        statusCode: 408,
      );
    } on SocketException {
      if (await _handleConnectionFailure(isRetry)) {
        return delete(endpoint, headers: headers, isRetry: true);
      }
      throw ApiException(
        message: 'Unable to connect to the server. Please check your internet connection and try again.',
        code: 'SERVER_UNAVAILABLE',
        statusCode: 503,
      );
    } catch (e) {
      if (e is ApiException) rethrow;
      final msg = e.toString().toLowerCase();
      if (msg.contains('xmlhttprequest') ||
          msg.contains('clientexception') ||
          msg.contains('connection refused') ||
          msg.contains('failed to connect')) {
        if (await _handleConnectionFailure(isRetry)) {
          return delete(endpoint, headers: headers, isRetry: true);
        }
        throw ApiException(
          message: 'Unable to connect to the server. Please check your internet connection and try again.',
          code: 'SERVER_UNAVAILABLE',
          statusCode: 503,
        );
      }
      if (e is ApiException) rethrow;
      throw ApiException(
        message: 'Network error occurred. Please check your connection.',
        code: 'NETWORK_ERROR',
      );
    }
  }

  Future<dynamic> postMultipart(
    String endpoint, {
    required List<int> fileBytes,
    required String filename,
    required String fileField,
    Map<String, String>? fields,
  }) async {
    try {
      final uri = _buildUri(endpoint);
      final request = http.MultipartRequest('POST', uri);
      if (_authToken != null && _authToken!.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $_authToken';
      }
      request.headers['Accept'] = 'application/json';
      if (fields != null) {
        request.fields.addAll(fields);
      }
      request.files.add(
        http.MultipartFile.fromBytes(fileField, fileBytes, filename: filename),
      );
      final streamedResponse = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamedResponse);
      return _handleRawResponse(response);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(
        message: 'Unable to upload the file. Please try again.',
        code: 'UPLOAD_ERROR',
      );
    }
  }

  /// Process response with automatic 401 token refresh & single retry
  Future<dynamic> _processResponse(
    http.Response response, {
    required Future<dynamic> Function() onRetry,
    required bool isRetry,
  }) async {
    final statusCode = response.statusCode;

    // 1. Success Range
    if (statusCode >= 200 && statusCode < 300) {
      return _extractData(response);
    }

    // 2. 401 Unauthorized handling (token expired or invalid)
    if (statusCode == 401) {
      if (!isRetry && onRefreshToken != null) {
        debugPrint('[ApiClient] Received 401. Attempting token refresh via Firebase SDK...');
        try {
          final freshToken = await onRefreshToken!();
          if (freshToken != null && freshToken.isNotEmpty) {
            debugPrint('[ApiClient] Token refresh succeeded. Retrying request once...');
            setAuthToken(freshToken);
            return await onRetry();
          }
        } catch (refreshErr) {
          debugPrint('[ApiClient] Token refresh attempt failed: $refreshErr');
        }
      }

      // If already retried or refresh failed conclusively
      debugPrint('[ApiClient] Session authentication confirmed invalid. Triggering session expiry...');
      _triggerSessionExpired('Your session has expired. Please sign in again.');
      throw ApiException(
        message: 'Your session has expired. Please sign in again.',
        code: 'UNAUTHORIZED',
        statusCode: 401,
      );
    }

    // 3. Other HTTP error responses
    return _handleRawResponse(response);
  }

  void _triggerSessionExpired(String reason) {
    if (_isHandlingSessionExpiry) return;
    _isHandlingSessionExpiry = true;
    try {
      onSessionExpired?.call(reason);
    } finally {
      Future.delayed(const Duration(seconds: 3), () {
        _isHandlingSessionExpiry = false;
      });
    }
  }

  dynamic _extractData(http.Response response) {
    dynamic jsonBody;
    try {
      jsonBody = jsonDecode(response.body);
    } catch (_) {
      return response.body;
    }

    if (jsonBody is Map<String, dynamic> && jsonBody.containsKey('data')) {
      return jsonBody['data'];
    }
    return jsonBody;
  }

  dynamic _handleRawResponse(http.Response response) {
    dynamic jsonBody;
    try {
      jsonBody = jsonDecode(response.body);
    } catch (_) {
      jsonBody = null;
    }

    final statusCode = response.statusCode;

    if (statusCode >= 200 && statusCode < 300) {
      return _extractData(response);
    }

    String errorMessage = 'Unable to complete your request. Please try again.';
    String? errorCode;
    dynamic errorDetails;

    if (jsonBody is Map<String, dynamic> && jsonBody.containsKey('error')) {
      final err = jsonBody['error'];
      if (err is Map<String, dynamic>) {
        errorMessage = err['message'] ?? errorMessage;
        errorCode = err['code'];
        errorDetails = err['details'];
      } else if (err is String) {
        errorMessage = err;
      }
    } else if (jsonBody is Map<String, dynamic> && jsonBody.containsKey('message')) {
      errorMessage = jsonBody['message'];
    }

    throw ApiException(
      message: errorMessage,
      code: errorCode,
      statusCode: statusCode,
      details: errorDetails,
    );
  }
}
