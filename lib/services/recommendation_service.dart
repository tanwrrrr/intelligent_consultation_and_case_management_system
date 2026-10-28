import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/recommendation_models.dart';

class RecommendationService {
  final ApiClient _apiClient;
  RecommendationService(this._apiClient);

  Future<List<LecturerRecommendationModel>> getRecommendations(RecommendationRequestModel req) async {
    final response = await _apiClient.post(
      ApiConstants.recommendations,
      body: req.toJson(),
    );
    final list = response['recommendations'] as List? ?? [];
    return list.map((r) => LecturerRecommendationModel.fromJson(r)).toList();
  }

  Future<Map<String, dynamic>> getWeights() async {
    final response = await _apiClient.get('${ApiConstants.recommendations}/weights');
    return response as Map<String, dynamic>? ?? {};
  }
}
