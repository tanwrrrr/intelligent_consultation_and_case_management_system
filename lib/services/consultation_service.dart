import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/consultation_models.dart';

class ConsultationService {
  final ApiClient _apiClient;

  ConsultationService(this._apiClient);

  Future<List<LecturerDiscoveryModel>> getLecturers({int? categoryId, String? search}) async {
    final query = <String, dynamic>{};
    if (categoryId != null) query['category_id'] = categoryId;
    if (search != null && search.isNotEmpty) query['search'] = search;

    final response = await _apiClient.get('${ApiConstants.consultations}/lecturers', queryParams: query);
    final list = response['lecturers'] as List? ?? [];
    return list.map((l) => LecturerDiscoveryModel.fromJson(l)).toList();
  }

  Future<List<ConsultationSlotModel>> getLecturerSlots(int lecturerProfileId, {String? date}) async {
    final query = <String, dynamic>{};
    if (date != null) query['date'] = date;

    final response = await _apiClient.get(
      '${ApiConstants.consultations}/lecturers/$lecturerProfileId/slots',
      queryParams: query,
    );
    final list = response['slots'] as List? ?? [];
    return list.map((s) => ConsultationSlotModel.fromJson(s)).toList();
  }

  Future<List<ConsultationSlotModel>> getMySlots() async {
    final response = await _apiClient.get(ApiConstants.consultationSlots);
    final list = response['slots'] as List? ?? [];
    return list.map((s) => ConsultationSlotModel.fromJson(s)).toList();
  }

  Future<void> createSlot({
    required String slotDate,
    required String startTime,
    required String endTime,
    String recurrenceType = 'NONE',
  }) async {
    await _apiClient.post(
      ApiConstants.consultationSlots,
      body: {
        'slot_date': slotDate,
        'start_time': startTime,
        'end_time': endTime,
        'recurrence_type': recurrenceType,
      },
    );
  }

  Future<void> deleteSlot(int slotId) async {
    await _apiClient.delete('${ApiConstants.consultationSlots}/$slotId');
  }

  Future<void> bookConsultation(Map<String, dynamic> data) async {
    await _apiClient.post(ApiConstants.bookConsultation, body: data);
  }

  Future<List<ConsultationModel>> getStudentConsultations({String? status}) async {
    final query = <String, dynamic>{};
    if (status != null && status.isNotEmpty && status != 'ALL') {
      query['status'] = status;
    }

    final response = await _apiClient.get('${ApiConstants.consultations}/student', queryParams: query);
    final list = response['consultations'] as List? ?? [];
    return list.map((c) => ConsultationModel.fromJson(c)).toList();
  }

  Future<List<ConsultationModel>> getLecturerConsultations({String? status}) async {
    final query = <String, dynamic>{};
    if (status != null && status.isNotEmpty && status != 'ALL') {
      query['status'] = status;
    }

    final response = await _apiClient.get('${ApiConstants.consultations}/lecturer', queryParams: query);
    final list = response['consultations'] as List? ?? [];
    return list.map((c) => ConsultationModel.fromJson(c)).toList();
  }

  Future<void> updateConsultationStatus(
    int consultationId, {
    required String status,
    String? rejectionReason,
    String? meetingLinkOrVenue,
  }) async {
    final body = <String, dynamic>{'status': status};
    if (rejectionReason != null) body['rejection_reason'] = rejectionReason;
    if (meetingLinkOrVenue != null) body['meeting_link_or_venue'] = meetingLinkOrVenue;

    await _apiClient.put('${ApiConstants.consultations}/$consultationId/status', body: body);
  }

  Future<void> cancelConsultation(int consultationId, {required String cancellationReason}) async {
    await _apiClient.put(
      '${ApiConstants.consultations}/$consultationId/cancel',
      body: {'cancellation_reason': cancellationReason},
    );
  }
}
