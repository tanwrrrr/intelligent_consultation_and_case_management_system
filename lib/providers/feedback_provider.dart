import 'package:flutter/material.dart';
import '../core/network/api_exception.dart';
import '../models/feedback_models.dart';
import '../services/feedback_service.dart';

class FeedbackProvider extends ChangeNotifier {
  final FeedbackService _service;

  bool _isLoading = false;
  String? _errorMessage;

  List<FeedbackModel> _myReviews = [];
  List<FeedbackModel> _currentLecturerReviews = [];
  LecturerReviewSummaryModel? _currentLecturerSummary;
  final Map<int, FeedbackModel?> _consultationFeedbackCache = {};

  FeedbackProvider(this._service);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<FeedbackModel> get myReviews => _myReviews;
  List<FeedbackModel> get currentLecturerReviews => _currentLecturerReviews;
  LecturerReviewSummaryModel? get currentLecturerSummary => _currentLecturerSummary;
  Map<int, FeedbackModel?> get consultationFeedbackCache => _consultationFeedbackCache;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  bool isFeedbackSubmitted(int consultationId) {
    return _consultationFeedbackCache.containsKey(consultationId) &&
        _consultationFeedbackCache[consultationId] != null;
  }

  void markSubmitted(int consultationId, {int rating = 5, String? comments}) {
    _consultationFeedbackCache[consultationId] = FeedbackModel(
      id: 0,
      consultationId: consultationId,
      studentProfileId: 0,
      lecturerProfileId: 0,
      rating: rating,
      comments: comments,
      createdAt: DateTime.now().toIso8601String(),
    );
    notifyListeners();
  }

  Future<bool> submitFeedback({
    required int consultationId,
    required int rating,
    String? comments,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final res = await _service.submitFeedback(
        consultationId: consultationId,
        rating: rating,
        comments: comments,
      );
      if (res['data'] != null) {
        _consultationFeedbackCache[consultationId] = FeedbackModel.fromJson(res['data'] as Map<String, dynamic>);
      } else {
        markSubmitted(consultationId, rating: rating, comments: comments);
      }
      try {
        await fetchMyReviews(silent: true);
      } catch (_) {}
      _isLoading = false;
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (e) {
      if (e is ApiException && (e.statusCode == 409 || e.message.toLowerCase().contains('already been submitted'))) {
        markSubmitted(consultationId, rating: rating, comments: comments);
        _errorMessage = null;
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = e is ApiException ? e.userFriendlyMessage : e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<FeedbackModel?> fetchConsultationFeedback(int consultationId) async {
    try {
      final fb = await _service.getConsultationFeedback(consultationId);
      _consultationFeedbackCache[consultationId] = fb;
      notifyListeners();
      return fb;
    } catch (_) {
      return null;
    }
  }

  Future<void> fetchLecturerReviews(int lecturerProfileId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final res = await _service.getLecturerReviews(lecturerProfileId);
      _currentLecturerReviews = res['reviews'] as List<FeedbackModel>;
      _currentLecturerSummary = res['summary'] as LecturerReviewSummaryModel;
    } catch (e) {
      _errorMessage = e is ApiException ? e.userFriendlyMessage : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchMyReviews({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      _myReviews = await _service.getMyReviews();
      _errorMessage = null;
    } catch (e) {
      if (!silent) {
        _errorMessage = e is ApiException ? e.userFriendlyMessage : e.toString();
      }
    } finally {
      if (!silent) _isLoading = false;
      notifyListeners();
    }
  }
}
