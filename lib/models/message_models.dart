class MessageFileModel {
  final int id;
  final int? messageId;
  final String fileName;
  final String fileType;
  final int fileSize;
  final String? firebaseStoragePath;
  final String downloadUrl;
  final String? localFilePath;
  final String? localServeUrl;
  final String? createdAt;
  final String? senderName;

  MessageFileModel({
    required this.id,
    this.messageId,
    required this.fileName,
    required this.fileType,
    required this.fileSize,
    this.firebaseStoragePath,
    required this.downloadUrl,
    this.localFilePath,
    this.localServeUrl,
    this.createdAt,
    this.senderName,
  });

  factory MessageFileModel.fromJson(Map<String, dynamic> json) {
    return MessageFileModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      messageId: json['message_id'] is int
          ? json['message_id']
          : int.tryParse(json['message_id']?.toString() ?? ''),
      fileName: json['file_name'] ?? 'Document',
      fileType: json['file_type'] ?? 'application/octet-stream',
      fileSize: json['file_size'] is int
          ? json['file_size']
          : int.tryParse(json['file_size']?.toString() ?? '0') ?? 0,
      firebaseStoragePath: json['firebase_storage_path'],
      downloadUrl: json['effective_download_url'] ?? json['local_serve_url'] ?? json['download_url'] ?? '',
      localFilePath: json['local_file_path'],
      localServeUrl: json['local_serve_url'],
      createdAt: json['created_at']?.toString(),
      senderName: json['sender_name'],
    );
  }

  String get formattedFileSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  bool get isPdf => fileType.toLowerCase().contains('pdf') || fileName.toLowerCase().endsWith('.pdf');
  bool get isWord => fileType.toLowerCase().contains('word') || fileName.toLowerCase().endsWith('.docx') || fileName.toLowerCase().endsWith('.doc');
  bool get isImage => fileType.toLowerCase().contains('image') || fileName.toLowerCase().endsWith('.png') || fileName.toLowerCase().endsWith('.jpg') || fileName.toLowerCase().endsWith('.jpeg');
}

class MessageModel {
  final int id;
  final int senderId;
  final String senderName;
  final int receiverId;
  final String? receiverName;
  final String messageText;
  final bool hasAttachment;
  final bool isRead;
  final int? consultationId;
  final int? caseId;
  final String createdAt;
  final List<MessageFileModel> attachments;

  MessageModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.receiverId,
    this.receiverName,
    required this.messageText,
    this.hasAttachment = false,
    this.isRead = false,
    this.consultationId,
    this.caseId,
    required this.createdAt,
    this.attachments = const [],
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    var rawAtt = json['attachments'];
    List<MessageFileModel> attList = [];
    if (rawAtt is List) {
      attList = rawAtt.map((a) => MessageFileModel.fromJson(a)).toList();
    }

    return MessageModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      senderId: json['sender_id'] is int
          ? json['sender_id']
          : int.tryParse(json['sender_id']?.toString() ?? '0') ?? 0,
      senderName: json['sender_name'] ?? 'User',
      receiverId: json['receiver_id'] is int
          ? json['receiver_id']
          : int.tryParse(json['receiver_id']?.toString() ?? '0') ?? 0,
      receiverName: json['receiver_name'],
      messageText: json['message_text'] ?? '',
      hasAttachment: json['has_attachment'] == 1 || json['has_attachment'] == true,
      isRead: json['is_read'] == 1 || json['is_read'] == true,
      consultationId: json['consultation_id'] is int
          ? json['consultation_id']
          : int.tryParse(json['consultation_id']?.toString() ?? ''),
      caseId: json['case_id'] is int
          ? json['case_id']
          : int.tryParse(json['case_id']?.toString() ?? ''),
      createdAt: json['created_at']?.toString() ?? '',
      attachments: attList,
    );
  }
}

class ConversationModel {
  final int otherUserId;
  final String otherUserName;
  final String otherUserRole; // STUDENT, LECTURER, ADMIN
  final String? otherUserTitle;
  final String? otherUserDepartment;
  final String? profilePictureUrl;
  final String lastMessage;
  final String lastMessageTime;
  final int unreadCount;
  final int? consultationId;
  final int? caseId;
  final String? caseTitle;
  final String? caseStatus;
  final String? consultationTitle;

  ConversationModel({
    required this.otherUserId,
    required this.otherUserName,
    required this.otherUserRole,
    this.otherUserTitle,
    this.otherUserDepartment,
    this.profilePictureUrl,
    required this.lastMessage,
    required this.lastMessageTime,
    this.unreadCount = 0,
    this.consultationId,
    this.caseId,
    this.caseTitle,
    this.caseStatus,
    this.consultationTitle,
  });

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    return ConversationModel(
      otherUserId: json['other_user_id'] is int
          ? json['other_user_id']
          : int.tryParse(json['other_user_id'].toString()) ?? 0,
      otherUserName: json['other_user_name'] ?? 'User',
      otherUserRole: (json['other_user_role'] ?? 'LECTURER').toString().toUpperCase(),
      otherUserTitle: json['other_user_title'],
      otherUserDepartment: json['other_user_department'],
      profilePictureUrl: json['profile_picture_url'],
      lastMessage: json['last_message'] ?? '',
      lastMessageTime: json['last_message_time']?.toString() ?? '',
      unreadCount: json['unread_count'] is int
          ? json['unread_count']
          : int.tryParse(json['unread_count']?.toString() ?? '0') ?? 0,
      consultationId: json['consultation_id'] is int
          ? json['consultation_id']
          : int.tryParse(json['consultation_id']?.toString() ?? ''),
      caseId: json['case_id'] is int
          ? json['case_id']
          : int.tryParse(json['case_id']?.toString() ?? ''),
      caseTitle: json['case_title'],
      caseStatus: json['case_status'],
      consultationTitle: json['consultation_title'],
    );
  }

  String get displayName {
    final title = otherUserTitle?.trim();
    final name = otherUserName.trim();
    if (title != null && title.isNotEmpty) {
      if (name.toLowerCase().startsWith(title.toLowerCase())) {
        return name;
      }
      return '$title $name';
    }
    return name;
  }
}
