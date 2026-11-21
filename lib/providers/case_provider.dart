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

  Future<void> fetchCases({String? status, bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      _cases = await _service.getCases(status: status);
      _errorMessage = null;
    } catch (e) {
      if (!silent) _errorMessage = e.toString();
    } finally {
      if (!silent) _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> fetchCaseDetail(int caseId, {bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      if (_selectedCase?.id != caseId) {
        _selectedCase = null;
        _followups = [];
      }
      notifyListeners();
    }
    try {
      final result = await _service.getCaseDetail(caseId);
      _selectedCase = result['case'] as CaseModel;
      _followups = result['followups'] as List<FollowUpModel>;
      _errorMessage = null;
      if (!silent) _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      if (!silent) _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> createCase(Map<String, dynamic> data) async {
    _errorMessage = null;
    try {
      await _service.createCase(data);
      await fetchCases(silent: true);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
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
      await fetchCaseDetail(caseId, silent: true);
      await fetchCases(silent: true);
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
      await fetchCaseDetail(caseId, silent: true);
      await fetchCases(silent: true);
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
