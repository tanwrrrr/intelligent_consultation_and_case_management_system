import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/feedback_models.dart';

class FeedbackService {
  final ApiClient _apiClient;
  FeedbackService(this._apiClient);

  Future<Map<String, dynamic>> submitFeedback({
    required int consultationId,
    required int rating,
    String? comments,
  }) async {
    final body = <String, dynamic>{
      'consultation_id': consultationId,
      'rating': rating,
    };
    if (comments != null && comments.isNotEmpty) {
      body['comments'] = comments;
    }

    final response = await _apiClient.post(
      ApiConstants.feedback,
      body: body,
    );
    return response as Map<String, dynamic>? ?? {};
  }

  Future<FeedbackModel?> getConsultationFeedback(int consultationId) async {
    final response = await _apiClient.get('${ApiConstants.feedback}/consultation/$consultationId');
    if (response['feedback'] != null) {
      return FeedbackModel.fromJson(response['feedback'] as Map<String, dynamic>);
    }
    return null;
  }

  Future<Map<String, dynamic>> getLecturerReviews(int lecturerProfileId) async {
    final response = await _apiClient.get('${ApiConstants.feedback}/lecturer/$lecturerProfileId');
    final rawReviews = response['reviews'] as List? ?? [];
    final reviews = rawReviews.map((r) => FeedbackModel.fromJson(r)).toList();
    final summary = LecturerReviewSummaryModel.fromJson(response['summary'] as Map<String, dynamic>? ?? {});
    return {'reviews': reviews, 'summary': summary};
  }

  Future<List<FeedbackModel>> getMyReviews() async {
    final response = await _apiClient.get('${ApiConstants.feedback}/my-reviews');
    final rawReviews = response['reviews'] as List? ?? [];
    return rawReviews.map((r) => FeedbackModel.fromJson(r)).toList();
  }
}
