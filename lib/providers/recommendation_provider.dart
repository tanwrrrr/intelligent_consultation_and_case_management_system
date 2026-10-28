import 'package:flutter/material.dart';
import '../models/recommendation_models.dart';
import '../services/recommendation_service.dart';

class RecommendationProvider extends ChangeNotifier {
  final RecommendationService _service;

  bool _isLoading = false;
  String? _errorMessage;

  List<LecturerRecommendationModel> _recommendations = [];
  Map<String, dynamic> _weightsConfig = {};
  RecommendationRequestModel? _lastRequest;

  RecommendationProvider(this._service);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<LecturerRecommendationModel> get recommendations => _recommendations;
  Map<String, dynamic> get weightsConfig => _weightsConfig;
  RecommendationRequestModel? get lastRequest => _lastRequest;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> fetchWeights() async {
    try {
      _weightsConfig = await _service.getWeights();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> fetchRecommendations(RecommendationRequestModel req) async {
    _isLoading = true;
    _errorMessage = null;
    _lastRequest = req;
    notifyListeners();

    try {
      _recommendations = await _service.getRecommendations(req);
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearResults() {
    _recommendations = [];
    _lastRequest = null;
    notifyListeners();
  }
}
