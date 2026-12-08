import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/attendance_waitlist_models.dart';

class AttendanceWaitlistService {
  final ApiClient _apiClient;
  AttendanceWaitlistService(this._apiClient);

  // --- ATTENDANCE ---
  Future<Map<String, dynamic>> recordAttendance({
    required int consultationId,
    required String status,
    String? remarks,
  }) async {
    final body = <String, dynamic>{
      'consultation_id': consultationId,
      'status': status,
    };
    if (remarks != null && remarks.isNotEmpty) body['remarks'] = remarks;

    final response = await _apiClient.post(
      '${ApiConstants.attendance}/record',
      body: body,
    );
    return response as Map<String, dynamic>? ?? {};
  }

  Future<AttendanceModel?> getConsultationAttendance(int consultationId) async {
    final response = await _apiClient.get('${ApiConstants.attendance}/consultation/$consultationId');
    if (response['attendance'] != null) {
      return AttendanceModel.fromJson(response['attendance'] as Map<String, dynamic>);
    }
    return null;
  }

  Future<Map<String, dynamic>> getAttendanceHistory() async {
    final response = await _apiClient.get('${ApiConstants.attendance}/history');
    final rawHistory = response['history'] as List? ?? [];
    final history = rawHistory.map((h) => AttendanceModel.fromJson(h)).toList();
    final stats = AttendanceStatsModel.fromJson(response['stats'] as Map<String, dynamic>? ?? {});
    return {'history': history, 'stats': stats};
  }

  // --- WAITING LIST ---
  Future<Map<String, dynamic>> joinWaitingList(Map<String, dynamic> data) async {
    final response = await _apiClient.post(
      '${ApiConstants.waitingList}/join',
      body: data,
    );
    return response as Map<String, dynamic>? ?? {};
  }

  Future<List<WaitingListModel>> getWaitingList() async {
    final response = await _apiClient.get(ApiConstants.waitingList);
    final list = response['waiting_list'] as List? ?? [];
    return list.map((w) => WaitingListModel.fromJson(w)).toList();
  }

  Future<void> cancelWaitingList(int waitlistId) async {
    await _apiClient.post('${ApiConstants.waitingList}/$waitlistId/cancel');
  }

  Future<void> declineOfferedSlot(int waitlistId) async {
    await _apiClient.post('${ApiConstants.waitingList}/$waitlistId/decline');
  }

  Future<int?> acceptOfferedSlot(int waitlistId) async {
    final response = await _apiClient.post(
      '${ApiConstants.waitingList}/$waitlistId/accept',
      body: {'waitlist_id': waitlistId},
    );
    return response['consultation_id'] as int?;
  }
}
