import 'package:flutter/material.dart';
import '../models/attendance_waitlist_models.dart';
import '../services/attendance_waitlist_service.dart';

class AttendanceWaitlistProvider extends ChangeNotifier {
  final AttendanceWaitlistService _service;

  bool _isLoading = false;
  String? _errorMessage;

  List<AttendanceModel> _attendanceHistory = [];
  AttendanceStatsModel? _attendanceStats;
  List<WaitingListModel> _waitingList = [];

  AttendanceWaitlistProvider(this._service);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<AttendanceModel> get attendanceHistory => _attendanceHistory;
  AttendanceStatsModel? get attendanceStats => _attendanceStats;
  List<WaitingListModel> get waitingList => _waitingList;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Attendance
  Future<void> fetchAttendanceHistory({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      final res = await _service.getAttendanceHistory();
      _attendanceHistory = res['history'] as List<AttendanceModel>;
      _attendanceStats = res['stats'] as AttendanceStatsModel;
      _errorMessage = null;
    } catch (e) {
      if (!silent) _errorMessage = e.toString();
    } finally {
      if (!silent) _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> recordAttendance({
    required int consultationId,
    required String status,
    String? remarks,
  }) async {
    _errorMessage = null;
    try {
      await _service.recordAttendance(
        consultationId: consultationId,
        status: status,
        remarks: remarks,
      );
      await fetchAttendanceHistory(silent: true);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  // Waiting list
  Future<void> fetchWaitingList({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      _waitingList = await _service.getWaitingList();
      _errorMessage = null;
    } catch (e) {
      if (!silent) _errorMessage = e.toString();
    } finally {
      if (!silent) _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> joinWaitingList(Map<String, dynamic> data) async {
    _errorMessage = null;
    try {
      await _service.joinWaitingList(data);
      await fetchWaitingList(silent: true);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> cancelWaitingList(int waitlistId) async {
    _errorMessage = null;
    try {
      await _service.cancelWaitingList(waitlistId);
      await fetchWaitingList(silent: true);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> declineOfferedSlot(int waitlistId) async {
    _errorMessage = null;
    try {
      await _service.declineOfferedSlot(waitlistId);
      await fetchWaitingList(silent: true);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<int?> acceptOfferedSlot(int waitlistId) async {
    try {
      final consultId = await _service.acceptOfferedSlot(waitlistId);
      await fetchWaitingList(silent: true);
      return consultId;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return null;
    }
  }
}
