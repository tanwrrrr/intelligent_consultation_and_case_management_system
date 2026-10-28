import 'package:flutter/foundation.dart';
import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';

class AdminService {
  final ApiClient _apiClient;

  AdminService(this._apiClient);

  Future<List<Map<String, dynamic>>> getAdminConsultations({
    String? status,
    String? mode,
    String? search,
  }) async {
    final query = <String, dynamic>{};
    if (status != null && status.isNotEmpty && status != 'ALL') query['status'] = status;
    if (mode != null && mode.isNotEmpty && mode != 'ALL') query['mode'] = mode;
    if (search != null && search.isNotEmpty) query['search'] = search;

    final response = await _apiClient.get(ApiConstants.adminConsultations, queryParams: query);
    final data = response as Map<String, dynamic>? ?? {};
    final list = data['consultations'] as List? ?? [];
    debugPrint('[AdminService] consultations parsed = ${list.length}');
    return List<Map<String, dynamic>>.from(list);
  }

  Future<List<Map<String, dynamic>>> getAdminCases({
    String? status,
    String? search,
  }) async {
    final query = <String, dynamic>{};
    if (status != null && status.isNotEmpty && status != 'ALL') query['status'] = status;
    if (search != null && search.isNotEmpty) query['search'] = search;

    final response = await _apiClient.get(ApiConstants.adminCases, queryParams: query);
    final data = response as Map<String, dynamic>? ?? {};
    final list = data['cases'] as List? ?? [];
    debugPrint('[AdminService] cases parsed = ${list.length}');
    return List<Map<String, dynamic>>.from(list);
  }

  Future<List<Map<String, dynamic>>> getAdminFeedback({
    String? rating,
    String? search,
  }) async {
    final query = <String, dynamic>{};
    if (rating != null && rating.isNotEmpty && rating != 'ALL') query['rating'] = rating;
    if (search != null && search.isNotEmpty) query['search'] = search;

    final response = await _apiClient.get(ApiConstants.adminFeedback, queryParams: query);
    final data = response as Map<String, dynamic>? ?? {};
    final list = data['feedback'] as List? ?? [];
    debugPrint('[AdminService] feedback parsed = ${list.length}');
    return List<Map<String, dynamic>>.from(list);
  }

  Future<Map<String, dynamic>> getRecommendationWeights() async {
    final response = await _apiClient.get(ApiConstants.recommendationWeights);
    final data = response as Map<String, dynamic>? ?? {};
    return data['weights'] as Map<String, dynamic>? ?? {};
  }

  Future<void> updateRecommendationWeights({
    required double expertiseWeight,
    required double availabilityWeight,
    required double ratingWeight,
  }) async {
    await _apiClient.put(
      ApiConstants.recommendationWeights,
      body: {
        'expertise_weight': expertiseWeight,
        'availability_weight': availabilityWeight,
        'rating_weight': ratingWeight,
      },
    );
  }
}
