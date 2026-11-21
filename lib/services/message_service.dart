import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/message_models.dart';

class MessageService {
  final ApiClient _apiClient;
  MessageService(this._apiClient);

  Future<List<ConversationModel>> getConversations() async {
    final response = await _apiClient.get('${ApiConstants.messages}/conversations');
    final list = response['conversations'] as List? ?? [];
    return list.map((c) => ConversationModel.fromJson(c)).toList();
  }

  Future<List<MessageModel>> getMessages(
    int otherUserId, {
    int? consultationId,
    int? caseId,
  }) async {
    final query = <String, dynamic>{};
    if (consultationId != null) query['consultation_id'] = consultationId;
    if (caseId != null) query['case_id'] = caseId;

    final response = await _apiClient.get(
      '${ApiConstants.messages}/conversations/$otherUserId',
      queryParams: query,
    );
    final list = response['messages'] as List? ?? [];
    return list.map((m) => MessageModel.fromJson(m)).toList();
  }

  Future<MessageModel> sendMessage({
    required int receiverId,
    required String messageText,
    int? consultationId,
    int? caseId,
    List<Map<String, dynamic>>? attachments,
  }) async {
    final body = <String, dynamic>{
      'receiver_id': receiverId,
      'message_text': messageText,
    };
    if (consultationId != null) body['consultation_id'] = consultationId;
    if (caseId != null) body['case_id'] = caseId;
    if (attachments != null && attachments.isNotEmpty) {
      body['attachments'] = attachments;
    }

    final response = await _apiClient.post(ApiConstants.messages, body: body);
    return MessageModel.fromJson(response['message'] as Map<String, dynamic>);
  }

  Future<List<MessageFileModel>> getSharedFiles({
    int? consultationId,
    int? caseId,
  }) async {
    final query = <String, dynamic>{};
    if (consultationId != null) query['consultation_id'] = consultationId;
    if (caseId != null) query['case_id'] = caseId;

    final response = await _apiClient.get(
      '${ApiConstants.messages}/files',
      queryParams: query,
    );
    final list = response['files'] as List? ?? [];
    return list.map((f) => MessageFileModel.fromJson(f)).toList();
  }

  Future<Map<String, dynamic>> uploadFile({
    required List<int> fileBytes,
    required String fileName,
    String contextType = 'messages',
    String contextId = 'general',
  }) async {
    final response = await _apiClient.postMultipart(
      '${ApiConstants.messages}/upload',
      fileBytes: fileBytes,
      filename: fileName,
      fileField: 'file',
      fields: {
        'context_type': contextType,
        'context_id': contextId,
      },
    );
    if (response is Map<String, dynamic> && response['attachment'] != null) {
      return response['attachment'] as Map<String, dynamic>;
    }
    return response as Map<String, dynamic>? ?? {};
  }
}
