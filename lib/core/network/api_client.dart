import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import 'api_exception.dart';

class ApiClient {
  final http.Client _client;
  String? _authToken;

  ApiClient({http.Client? client}) : _client = client ?? http.Client();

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
    final fullUrl = path.startsWith('http') ? path : '$base$path';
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

  Future<dynamic> get(String endpoint, {Map<String, dynamic>? queryParams, Map<String, String>? headers}) async {
    try {
      final uri = _buildUri(endpoint, queryParams);
      final response = await _client.get(uri, headers: _buildHeaders(extraHeaders: headers));
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Cannot connect to backend server. Please verify the Flask server is running.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: 'Network request failed: ${e.toString()}');
    }
  }

  Future<dynamic> post(String endpoint, {dynamic body, Map<String, String>? headers}) async {
    try {
      final uri = _buildUri(endpoint);
      final response = await _client.post(
        uri,
        headers: _buildHeaders(extraHeaders: headers),
        body: body != null ? jsonEncode(body) : null,
      );
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Cannot connect to backend server. Please verify the Flask server is running.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: 'Network request failed: ${e.toString()}');
    }
  }

  Future<dynamic> put(String endpoint, {dynamic body, Map<String, String>? headers}) async {
    try {
      final uri = _buildUri(endpoint);
      final response = await _client.put(
        uri,
        headers: _buildHeaders(extraHeaders: headers),
        body: body != null ? jsonEncode(body) : null,
      );
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Cannot connect to backend server. Please verify the Flask server is running.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: 'Network request failed: ${e.toString()}');
    }
  }

  Future<dynamic> delete(String endpoint, {Map<String, String>? headers}) async {
    try {
      final uri = _buildUri(endpoint);
      final response = await _client.delete(uri, headers: _buildHeaders(extraHeaders: headers));
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(message: 'Cannot connect to backend server. Please verify the Flask server is running.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: 'Network request failed: ${e.toString()}');
    }
  }

  dynamic _handleResponse(http.Response response) {
    dynamic jsonBody;
    try {
      jsonBody = jsonDecode(response.body);
    } catch (_) {
      jsonBody = null;
    }

    final statusCode = response.statusCode;

    if (statusCode >= 200 && statusCode < 300) {
      if (jsonBody is Map<String, dynamic> && jsonBody.containsKey('data')) {
        return jsonBody['data'];
      }
      return jsonBody;
    }

    // Handle error response
    String errorMessage = 'Request failed with status $statusCode';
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
