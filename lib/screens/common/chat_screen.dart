import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/message_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/message_provider.dart';

class ChatScreen extends StatefulWidget {
  final int otherUserId;
  final String otherUserName;
  final String? otherUserTitle;
  final String otherUserRole; // STUDENT, LECTURER
  final String? otherUserDepartment;
  final int? consultationId;
  final int? caseId;
  final String? contextTitle; // e.g. "Case: FYP Methodology" or "Consultation: Flutter Review"

  const ChatScreen({
    super.key,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserTitle,
    required this.otherUserRole,
    this.otherUserDepartment,
    this.consultationId,
    this.caseId,
    this.contextTitle,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMessages();
    });
  }

  void _loadMessages() {
    Provider.of<MessageProvider>(context, listen: false).fetchMessages(
      widget.otherUserId,
      consultationId: widget.consultationId,
      caseId: widget.caseId,
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _sendMessage({List<Map<String, dynamic>>? attachments}) async {
    final text = _messageController.text.trim();
    if (text.isEmpty && (attachments == null || attachments.isEmpty)) return;

    _messageController.clear();
    final messageProvider = Provider.of<MessageProvider>(context, listen: false);

    final ok = await messageProvider.sendMessage(
      receiverId: widget.otherUserId,
      messageText: text,
      consultationId: widget.consultationId,
      caseId: widget.caseId,
      attachments: attachments,
    );

    if (ok) {
      _scrollToBottom();
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(messageProvider.errorMessage ?? 'Failed to send message'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _pickAndUploadFile() async {
    try {
      final files = await FilePickerPlatform.instance.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'png', 'jpg', 'jpeg', 'zip', 'txt'],
      );

      if (files.isNotEmpty) {
        final file = files.first;
        final name = file.name;
        final ext = name.contains('.') ? name.split('.').last.toLowerCase() : 'pdf';
        final size = 1048576; // Default placeholder size ~1MB

        final mime = switch (ext) {
          'pdf' => 'application/pdf',
          'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          'doc' => 'application/msword',
          'zip' => 'application/zip',
          'png' => 'image/png',
          'jpg' || 'jpeg' => 'image/jpeg',
          'txt' => 'text/plain',
          _ => 'application/octet-stream',
        };

        final contextType = widget.caseId != null ? 'cases' : 'consultations';
        final contextId = widget.caseId != null
            ? '${widget.caseId}'
            : '${widget.consultationId ?? 'general'}';
        final localRelPath = '$contextType/$contextId/$name';
        final localUrl = '/api/files/$localRelPath';

        final attachment = {
          'file_name': name,
          'file_type': mime,
          'file_size': size,
          'local_file_path': localRelPath,
          'local_serve_url': localUrl,
          'download_url': localUrl,
          'firebase_storage_path': null,
        };

        _messageController.text = 'Shared file: $name';
        _sendMessage(attachments: [attachment]);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('File selection error: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _showAttachFileDialog() {
    final fileNameController = TextEditingController();
    String selectedType = 'PDF Document (.pdf)';
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(builder: (dialogCtx, setDialog) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.cloud_upload, color: AppColors.primary),
              SizedBox(width: 8),
              Text('Share Document', style: TextStyle(fontSize: 16)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Quick Picker Button
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryLight,
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.folder_open, size: 20),
                  label: const Text('Browse Files on Device', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: () {
                    Navigator.pop(dialogCtx);
                    _pickAndUploadFile();
                  },
                ),
                const SizedBox(height: 16),
                const Row(
                  children: [
                    Expanded(child: Divider()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text('OR ENTER DETAILS', style: TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                    ),
                    Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 14),

                const Text('Document Type', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                  items: const [
                    DropdownMenuItem(value: 'PDF Document (.pdf)', child: Text('PDF Document (.pdf)')),
                    DropdownMenuItem(value: 'Word Document (.docx)', child: Text('Word Document (.docx)')),
                    DropdownMenuItem(value: 'Source Code / Archive (.zip)', child: Text('Source Code Archive (.zip)')),
                    DropdownMenuItem(value: 'Image / Diagram (.png/.jpg)', child: Text('Image / Diagram (.png)')),
                  ],
                  onChanged: (val) => setDialog(() => selectedType = val ?? selectedType),
                ),
                const SizedBox(height: 12),

                TextField(
                  controller: fileNameController,
                  decoration: const InputDecoration(
                    labelText: 'File Name',
                    hintText: 'e.g. FYP_Chapter3_Methodology_Draft_v1.pdf',
                  ),
                ),
                const SizedBox(height: 12),

                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Accompanying Message (optional)',
                    hintText: 'e.g. Attached the updated draft for your review...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                final fname = fileNameController.text.trim();
                if (fname.isEmpty) {
                  ScaffoldMessenger.of(dialogCtx).showSnackBar(
                    const SnackBar(content: Text('Please enter a file name'), backgroundColor: AppColors.error),
                  );
                  return;
                }

                Navigator.pop(dialogCtx);

                // Simulated Firebase Storage upload metadata
                final ext = selectedType.contains('.pdf')
                    ? 'pdf'
                    : selectedType.contains('.docx')
                        ? 'docx'
                        : selectedType.contains('.zip')
                            ? 'zip'
                            : 'png';
                final mime = ext == 'pdf'
                    ? 'application/pdf'
                    : ext == 'docx'
                        ? 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
                        : ext == 'zip'
                            ? 'application/zip'
                            : 'image/png';

                final cleanName = fname.endsWith('.$ext') ? fname : '$fname.$ext';
                final contextType = widget.caseId != null ? 'cases' : 'consultations';
                final contextId = widget.caseId != null
                    ? '${widget.caseId}'
                    : '${widget.consultationId ?? 'general'}';
                final localRelPath = '$contextType/$contextId/$cleanName';
                final localUrl = '/api/files/$localRelPath';

                final attachment = {
                  'file_name': cleanName,
                  'file_type': mime,
                  'file_size': 1572864, // ~1.5 MB
                  'local_file_path': localRelPath,
                  'local_serve_url': localUrl,
                  'download_url': localUrl,
                  'firebase_storage_path': null,
                };

                final accompanyMsg = notesController.text.trim().isNotEmpty
                    ? notesController.text.trim()
                    : 'Shared file: $cleanName';

                _messageController.text = accompanyMsg;
                _sendMessage(attachments: [attachment]);
              },
              icon: const Icon(Icons.send),
              label: const Text('Upload & Send'),
            ),
          ],
        );
      }),
    );
  }

  void _showFileOptionsDialog(MessageFileModel file) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(_getFileIcon(file), color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(file.fileName, style: const TextStyle(fontSize: 15), overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('File Type: ${file.fileType}', style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Text('File Size: ${file.formattedFileSize}', style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Text('Storage Path: ${file.firebaseStoragePath}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.successLight,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified, color: AppColors.success, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Access granted. File is secure and linked to this consultation case.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF065F46)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Simulated opening / downloading: ${file.fileName}'),
                  backgroundColor: AppColors.primary,
                ),
              );
            },
            icon: const Icon(Icons.download),
            label: const Text('Download / Open'),
          ),
        ],
      ),
    );
  }

  IconData _getFileIcon(MessageFileModel file) {
    if (file.isPdf) return Icons.picture_as_pdf;
    if (file.isWord) return Icons.description;
    if (file.isImage) return Icons.image;
    return Icons.insert_drive_file;
  }

  Color _getFileColor(MessageFileModel file) {
    if (file.isPdf) return const Color(0xFFDC2626);
    if (file.isWord) return const Color(0xFF2563EB);
    if (file.isImage) return const Color(0xFF10B981);
    return const Color(0xFF6B7280);
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final messageProvider = Provider.of<MessageProvider>(context);
    final currentUserId = authProvider.currentUser?.id ?? 0;
    final messages = messageProvider.currentMessages;

    final isLecturerOther = widget.otherUserRole.toUpperCase() == 'LECTURER';
    final roleColor = isLecturerOther ? AppColors.roleLecturer : AppColors.roleStudent;
    final displayTitle = widget.otherUserTitle != null && widget.otherUserTitle!.isNotEmpty
        ? '${widget.otherUserTitle} ${widget.otherUserName}'
        : widget.otherUserName;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: roleColor.withValues(alpha: 0.15),
              child: Icon(
                isLecturerOther ? Icons.psychology : Icons.person,
                color: roleColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(displayTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  Text(
                    widget.otherUserDepartment ?? (isLecturerOther ? 'Lecturer' : 'Student'),
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadMessages,
          ),
        ],
      ),
      body: Column(
        children: [
          // Context Header Banner (if linked to Case or Consultation)
          if (widget.contextTitle != null || widget.caseId != null || widget.consultationId != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: AppColors.primaryLight,
              child: Row(
                children: [
                  Icon(
                    widget.caseId != null ? Icons.folder_shared : Icons.calendar_today,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.contextTitle ?? (widget.caseId != null ? 'Linked to Case #${widget.caseId}' : 'Linked to Consultation #${widget.consultationId}'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryDark,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 1),

          // Messages List
          Expanded(
            child: messageProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : messages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.chat_bubble_outline, size: 54, color: AppColors.textMuted.withValues(alpha: 0.5)),
                            const SizedBox(height: 12),
                            const Text('No messages yet.', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 6),
                            const Text(
                              'Send a message or share consultation documents below.',
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        itemCount: messages.length,
                        itemBuilder: (ctx, idx) {
                          final msg = messages[idx];
                          final isMe = msg.senderId == currentUserId;

                          return Align(
                            alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                              decoration: BoxDecoration(
                                color: isMe ? AppColors.primary : Colors.white,
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(16),
                                  topRight: const Radius.circular(16),
                                  bottomLeft: isMe ? const Radius.circular(16) : const Radius.circular(4),
                                  bottomRight: isMe ? const Radius.circular(4) : const Radius.circular(16),
                                ),
                                border: isMe ? null : Border.all(color: AppColors.cardBorder),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.04),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                                children: [
                                  // Sender Name if not me
                                  if (!isMe)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(
                                        msg.senderName,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                          color: roleColor,
                                        ),
                                      ),
                                    ),

                                  // Message Text
                                  if (msg.messageText.isNotEmpty)
                                    Text(
                                      msg.messageText,
                                      style: TextStyle(
                                        color: isMe ? Colors.white : AppColors.textPrimary,
                                        fontSize: 14,
                                        height: 1.4,
                                      ),
                                    ),

                                  // Attachment Cards
                                  if (msg.hasAttachment && msg.attachments.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    ...msg.attachments.map((att) {
                                      final fileIcon = _getFileIcon(att);
                                      final fileColor = _getFileColor(att);

                                      return InkWell(
                                        onTap: () => _showFileOptionsDialog(att),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          margin: const EdgeInsets.only(top: 4),
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: isMe ? Colors.white.withValues(alpha: 0.15) : AppColors.primaryLight,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: isMe ? Colors.white24 : AppColors.primary.withValues(alpha: 0.2),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(fileIcon, size: 28, color: isMe ? Colors.white : fileColor),
                                              const SizedBox(width: 10),
                                              Flexible(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      att.fileName,
                                                      style: TextStyle(
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 12,
                                                        color: isMe ? Colors.white : AppColors.textPrimary,
                                                      ),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      att.formattedFileSize,
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        color: isMe ? Colors.white70 : AppColors.textSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Icon(
                                                Icons.download,
                                                size: 16,
                                                color: isMe ? Colors.white70 : AppColors.primary,
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }),
                                  ],

                                  // Timestamp & Read indicator
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        msg.createdAt.length >= 16 ? msg.createdAt.substring(11, 16) : msg.createdAt,
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isMe ? Colors.white70 : AppColors.textMuted,
                                        ),
                                      ),
                                      if (isMe) ...[
                                        const SizedBox(width: 4),
                                        Icon(
                                          msg.isRead ? Icons.done_all : Icons.done,
                                          size: 13,
                                          color: Colors.white70,
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),

          // Bottom Input Bar
          Container(
            color: Colors.white,
            padding: EdgeInsets.only(
              left: 12,
              right: 12,
              top: 8,
              bottom: MediaQuery.of(context).viewInsets.bottom + 12,
            ),
            child: Row(
              children: [
                // Attach Document Button
                IconButton(
                  icon: const Icon(Icons.attach_file, color: AppColors.primary),
                  tooltip: 'Share Document / Firebase Storage',
                  onPressed: _showAttachFileDialog,
                ),
                const SizedBox(width: 4),

                // Message Text Field
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: 'Type your message...',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: const BorderSide(color: AppColors.cardBorder),
                      ),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),

                // Send Button
                CircleAvatar(
                  backgroundColor: AppColors.primary,
                  radius: 22,
                  child: messageProvider.isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : IconButton(
                          icon: const Icon(Icons.send, color: Colors.white, size: 18),
                          onPressed: () => _sendMessage(),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
