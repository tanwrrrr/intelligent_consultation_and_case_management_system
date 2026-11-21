import 'package:flutter/material.dart';
import '../models/message_models.dart';
import '../services/message_service.dart';

class MessageProvider extends ChangeNotifier {
  final MessageService _service;
  static MessageProvider? instance;

  bool _isLoadingConversations = false;
  bool _isLoadingMessages = false;
  bool _isUploading = false;
  bool _isSending = false;
  String? _errorMessage;

  List<ConversationModel> _conversations = [];
  List<MessageModel> _currentMessages = [];
  List<MessageFileModel> _sharedFiles = [];
  String? _activeConversationKey;
  int? _activeOtherUserId;
  int? _activeConsultationId;
  int? _activeCaseId;

  MessageProvider(this._service) {
    instance = this;
  }

  int get totalUnreadCount => _conversations.fold<int>(0, (sum, c) => sum + c.unreadCount);

  bool get isLoading => _isLoadingConversations;
  bool get isUploading => _isUploading;
  bool get isLoadingMessages => _isLoadingMessages;
  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;
  List<ConversationModel> get conversations => _conversations;
  List<MessageModel> get currentMessages => _currentMessages;
  List<MessageFileModel> get sharedFiles => _sharedFiles;

  String buildConversationKey(int otherUserId, int? consultationId, int? caseId) =>
      '$otherUserId:${consultationId ?? ""}:${caseId ?? ""}';

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void clearActiveChat({String? expectedKey}) {
    if (expectedKey != null && _activeConversationKey != expectedKey) {
      return;
    }
    _activeConversationKey = null;
    _activeOtherUserId = null;
    _activeConsultationId = null;
    _activeCaseId = null;
  }

  /// Clears previous chat messages without firing notifyListeners() during initState/build.
  void clearMessagesSilent({
    required int otherUserId,
    int? consultationId,
    int? caseId,
  }) {
    _currentMessages = [];
    _sharedFiles = [];
    _errorMessage = null;
    _isLoadingMessages = false;
    _activeConversationKey = buildConversationKey(otherUserId, consultationId, caseId);
    _activeOtherUserId = otherUserId;
    _activeConsultationId = consultationId;
    _activeCaseId = caseId;
  }

  void clearMessages() {
    _currentMessages = [];
    _sharedFiles = [];
    _errorMessage = null;
    _isLoadingMessages = false;
    clearActiveChat();
    notifyListeners();
  }

  Future<void> fetchConversations({bool silent = false}) async {
    if (!silent) {
      _isLoadingConversations = true;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      _conversations = await _service.getConversations();
    } catch (e) {
      if (!silent) {
        _errorMessage = e.toString();
      }
    } finally {
      if (!silent) {
        _isLoadingConversations = false;
      }
      notifyListeners();
    }
  }

  Future<void> refreshActiveChatSilent() async {
    if (_activeOtherUserId == null || _activeConversationKey == null) return;
    await fetchMessages(
      _activeOtherUserId!,
      consultationId: _activeConsultationId,
      caseId: _activeCaseId,
      silent: true,
    );
  }

  bool _messagesDiffer(List<MessageModel> a, List<MessageModel> b) {
    if (a.length != b.length) return true;
    for (int i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].isRead != b[i].isRead || a[i].messageText != b[i].messageText) {
        return true;
      }
    }
    return false;
  }

  Future<void> fetchMessages(
    int otherUserId, {
    int? consultationId,
    int? caseId,
    bool silent = false,
  }) async {
    final key = buildConversationKey(otherUserId, consultationId, caseId);
    _activeConversationKey = key;
    _activeOtherUserId = otherUserId;
    _activeConsultationId = consultationId;
    _activeCaseId = caseId;

    if (!silent) {
      _isLoadingMessages = true;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      final msgs = await _service.getMessages(
        otherUserId,
        consultationId: consultationId,
        caseId: caseId,
      );
      if (_activeConversationKey == key || _activeConversationKey == null) {
        _activeConversationKey = key;
        final changed = !silent || _messagesDiffer(_currentMessages, msgs);
        _currentMessages = msgs;
        if (!silent) _isLoadingMessages = false;
        if (changed) notifyListeners();
      }
    } catch (e) {
      if (!silent) {
        _errorMessage = e.toString();
      }
    } finally {
      if (_isLoadingMessages) {
        _isLoadingMessages = false;
        notifyListeners();
      }
    }
  }

  Future<bool> sendMessage({
    required int receiverId,
    required String messageText,
    int? consultationId,
    int? caseId,
    List<Map<String, dynamic>>? attachments,
  }) async {
    final key = buildConversationKey(receiverId, consultationId, caseId);
    _activeConversationKey = key;
    _activeOtherUserId = receiverId;
    _activeConsultationId = consultationId;
    _activeCaseId = caseId;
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
      final alreadyPresent = _currentMessages.any((m) => m.id == newMsg.id);
      if (!alreadyPresent) {
        _currentMessages = [..._currentMessages, newMsg];
      }
      _isSending = false;
      notifyListeners();

      // Immediately refresh canonical list from server silently so timestamps & attachments are exact
      await fetchMessages(
        receiverId,
        consultationId: consultationId,
        caseId: caseId,
        silent: true,
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isSending = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> fetchSharedFiles({int? consultationId, int? caseId}) async {
    _isLoadingConversations = true;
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
      _isLoadingConversations = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> uploadFile({
    required List<int> fileBytes,
    required String fileName,
    String contextType = 'messages',
    String contextId = 'general',
  }) async {
    _isUploading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final attachment = await _service.uploadFile(
        fileBytes: fileBytes,
        fileName: fileName,
        contextType: contextType,
        contextId: contextId,
      );
      _isUploading = false;
      notifyListeners();
      return attachment;
    } catch (e) {
      _errorMessage = e.toString();
      _isUploading = false;
      notifyListeners();
      return null;
    }
  }
}
