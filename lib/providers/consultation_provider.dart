import 'package:flutter/material.dart';
import '../models/consultation_models.dart';
import '../services/consultation_service.dart';

class ConsultationProvider extends ChangeNotifier {
  final ConsultationService _service;

  bool _isLoading = false;
  String? _errorMessage;

  List<LecturerDiscoveryModel> _lecturers = [];
  List<ConsultationSlotModel> _lecturerSlots = [];
  List<ConsultationSlotModel> _mySlots = [];
  List<ConsultationModel> _studentConsultations = [];
  List<ConsultationModel> _lecturerConsultations = [];

  ConsultationProvider(this._service);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<LecturerDiscoveryModel> get lecturers => _lecturers;
  List<ConsultationSlotModel> get lecturerSlots => _lecturerSlots;
  List<ConsultationSlotModel> get mySlots => _mySlots;
  List<ConsultationModel> get studentConsultations => _studentConsultations;
  List<ConsultationModel> get lecturerConsultations => _lecturerConsultations;

  Future<void> fetchLecturers({int? categoryId, String? search}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _lecturers = await _service.getLecturers(categoryId: categoryId, search: search);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchLecturerSlots(int lecturerProfileId, {String? date}) async {
    try {
      _lecturerSlots = await _service.getLecturerSlots(lecturerProfileId, date: date);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> fetchMySlots() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _mySlots = await _service.getMySlots();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> createSlot({
    required String slotDate,
    required String startTime,
    required String endTime,
    String recurrenceType = 'NONE',
  }) async {
    try {
      await _service.createSlot(
        slotDate: slotDate,
        startTime: startTime,
        endTime: endTime,
        recurrenceType: recurrenceType,
      );
      await fetchMySlots();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteSlot(int slotId) async {
    try {
      await _service.deleteSlot(slotId);
      await fetchMySlots();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> bookConsultation(Map<String, dynamic> data) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.bookConsultation(data);
      _isLoading = false;
      await fetchStudentConsultations();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> fetchStudentConsultations({String? status}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _studentConsultations = await _service.getStudentConsultations(status: status);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchLecturerConsultations({String? status}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _lecturerConsultations = await _service.getLecturerConsultations(status: status);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateConsultationStatus(
    int consultationId, {
    required String status,
    String? rejectionReason,
    String? meetingLinkOrVenue,
  }) async {
    try {
      await _service.updateConsultationStatus(
        consultationId,
        status: status,
        rejectionReason: rejectionReason,
        meetingLinkOrVenue: meetingLinkOrVenue,
      );
      await fetchLecturerConsultations();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> cancelConsultation(int consultationId, {required String cancellationReason}) async {
    try {
      await _service.cancelConsultation(consultationId, cancellationReason: cancellationReason);
      await fetchStudentConsultations();
      await fetchLecturerConsultations();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
