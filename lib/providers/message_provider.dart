import 'package:flutter/material.dart';
import '../models/message_models.dart';
import '../services/message_service.dart';

class MessageProvider extends ChangeNotifier {
  final MessageService _service;

  bool _isLoading = false;
  bool _isSending = false;
  String? _errorMessage;

  List<ConversationModel> _conversations = [];
  List<MessageModel> _currentMessages = [];
  List<MessageFileModel> _sharedFiles = [];

  MessageProvider(this._service);

  bool get isLoading => _isLoading;
  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;
  List<ConversationModel> get conversations => _conversations;
  List<MessageModel> get currentMessages => _currentMessages;
  List<MessageFileModel> get sharedFiles => _sharedFiles;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> fetchConversations() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _conversations = await _service.getConversations();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchMessages(
    int otherUserId, {
    int? consultationId,
    int? caseId,
    bool silent = false,
  }) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      _currentMessages = await _service.getMessages(
        otherUserId,
        consultationId: consultationId,
        caseId: caseId,
      );
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      if (!silent) _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> sendMessage({
    required int receiverId,
    required String messageText,
    int? consultationId,
    int? caseId,
    List<Map<String, dynamic>>? attachments,
  }) async {
    _isSending = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final newMsg = await _service.sendMessage(
        receiverId: receiverId,
        messageText: messageText,
        consultationId: consultationId,
        caseId: caseId,
        attachments: attachments,
      );
      _currentMessages.add(newMsg);
      _isSending = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isSending = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> fetchSharedFiles({int? consultationId, int? caseId}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _sharedFiles = await _service.getSharedFiles(
        consultationId: consultationId,
        caseId: caseId,
      );
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
