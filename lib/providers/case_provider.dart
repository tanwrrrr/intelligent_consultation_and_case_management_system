import 'package:flutter/material.dart';
import '../models/case_models.dart';
import '../services/case_service.dart';

class CaseProvider extends ChangeNotifier {
  final CaseService _service;

  bool _isLoading = false;
  String? _errorMessage;

  List<CaseModel> _cases = [];
  CaseModel? _selectedCase;
  List<FollowUpModel> _followups = [];
  List<ConsultableStudent> _consultableStudents = [];

  CaseProvider(this._service);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<CaseModel> get cases => _cases;
  CaseModel? get selectedCase => _selectedCase;
  List<FollowUpModel> get followups => _followups;
  List<ConsultableStudent> get consultableStudents => _consultableStudents;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> fetchCases({String? status}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _cases = await _service.getCases(status: status);
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> fetchCaseDetail(int caseId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final result = await _service.getCaseDetail(caseId);
      _selectedCase = result['case'] as CaseModel;
      _followups = result['followups'] as List<FollowUpModel>;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> createCase(Map<String, dynamic> data) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _service.createCase(data);
      await fetchCases();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateCaseStatus(
    int caseId, {
    required String status,
    String? resolutionSummary,
    int? progressPercentage,
  }) async {
    try {
      await _service.updateCaseStatus(
        caseId,
        status: status,
        resolutionSummary: resolutionSummary,
        progressPercentage: progressPercentage,
      );
      await fetchCaseDetail(caseId);
      await fetchCases();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> addFollowup(
    int caseId, {
    required String title,
    required String notes,
    String? actionItems,
    int progressPercentage = 0,
    int? consultationId,
  }) async {
    try {
      await _service.addFollowup(
        caseId,
        title: title,
        notes: notes,
        actionItems: actionItems,
        progressPercentage: progressPercentage,
        consultationId: consultationId,
      );
      await fetchCaseDetail(caseId);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> fetchConsultableStudents() async {
    try {
      _consultableStudents = await _service.getConsultableStudents();
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }
}
