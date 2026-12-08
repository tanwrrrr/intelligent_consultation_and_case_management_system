import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/file_download_helper.dart';
import '../../models/message_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/message_provider.dart';
import '../../providers/notification_provider.dart';

class _StagedUploadFile {
  final String name;
  final int size;
  final List<int> bytes;
  final String extension;

  const _StagedUploadFile({
    required this.name,
    required this.size,
    required this.bytes,
    required this.extension,
  });

  bool get isImage {
    final ext = extension.toLowerCase();
    return ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'].contains(ext);
  }

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1048576) return '${(size / 1024).toStringAsFixed(1)} KB';
    return '${(size / 1048576).toStringAsFixed(1)} MB';
  }
}

class ChatScreen extends StatefulWidget {
  final int otherUserId;
  final String otherUserName;
  final String? otherUserTitle;
  final String otherUserRole; // STUDENT, LECTURER
  final String? otherUserDepartment;
  final int? consultationId;
  final int? caseId;
  final String? contextTitle; // e.g. "FYP Methodology" or "Flutter Review"
  final String? caseStatus;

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
    this.caseStatus,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final GlobalKey _unreadDividerKey = GlobalKey();
  Timer? _livePollTimer;

  bool _hasCompletedInitialScroll = false;
  int? _initialFirstUnreadId;
  int _initialUnreadCount = 0;
  int _lastKnownMessageCount = 0;

  @override
  void initState() {
    super.initState();
    // Clear any previous conversation state silently without triggering notifyListeners() during build
    Provider.of<MessageProvider>(context, listen: false).clearMessagesSilent(
      otherUserId: widget.otherUserId,
      consultationId: widget.consultationId,
      caseId: widget.caseId,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMessages(isInitial: true);
      _startLivePolling();
    });
  }

  void _startLivePolling() {
    _livePollTimer?.cancel();
    _livePollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) return;
      _pollLatestMessages();
    });
  }

  Future<void> _pollLatestMessages() async {
    final msgProvider = Provider.of<MessageProvider>(context, listen: false);

    final wasNearBottom = _isNearBottom();
    final prevCount = msgProvider.currentMessages.length;

    await msgProvider.fetchMessages(
      widget.otherUserId,
      consultationId: widget.consultationId,
      caseId: widget.caseId,
      silent: true,
    );

    if (!mounted) return;
    final newCount = msgProvider.currentMessages.length;
    if (newCount > prevCount) {
      _lastKnownMessageCount = newCount;
      NotificationProvider.instance?.fetchUnreadCount();
      if (wasNearBottom) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom(animate: true));
      }
    }
  }

  bool _isNearBottom() {
    if (!_scrollController.hasClients) return true;
    final pos = _scrollController.position;
    return (pos.maxScrollExtent - pos.pixels) <= 180;
  }

  Future<void> _loadMessages({bool isInitial = false}) async {
    final msgProvider = Provider.of<MessageProvider>(context, listen: false);
    final currentUserId = Provider.of<AuthProvider>(context, listen: false).currentUser?.id;

    await msgProvider.fetchMessages(
      widget.otherUserId,
      consultationId: widget.consultationId,
      caseId: widget.caseId,
    );

    if (!mounted) return;
    NotificationProvider.instance?.fetchUnreadCount();
    final msgs = msgProvider.currentMessages;
    _lastKnownMessageCount = msgs.length;

    if (isInitial) {
      final unreadIncoming = msgs
          .where((m) => currentUserId != null && m.senderId != currentUserId && !m.isRead)
          .toList();
      if (unreadIncoming.isNotEmpty) {
        setState(() {
          _initialFirstUnreadId = unreadIncoming.first.id;
          _initialUnreadCount = unreadIncoming.length;
        });
      } else {
        _initialFirstUnreadId = null;
        _initialUnreadCount = 0;
      }

      _hasCompletedInitialScroll = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _performInitialScroll());
    } else if (_isNearBottom()) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom(animate: true));
    }
  }

  void _performInitialScroll() {
    if (!mounted || _hasCompletedInitialScroll) return;
    if (_initialFirstUnreadId != null && _unreadDividerKey.currentContext != null) {
      _hasCompletedInitialScroll = true;
      Scrollable.ensureVisible(
        _unreadDividerKey.currentContext!,
        alignment: 0.12,
        duration: Duration.zero,
      );
      return;
    }
    if (_scrollController.hasClients) {
      _hasCompletedInitialScroll = true;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    }
  }

  @override
  void dispose() {
    _livePollTimer?.cancel();
    final myKey = MessageProvider.instance?.buildConversationKey(
      widget.otherUserId,
      widget.consultationId,
      widget.caseId,
    );
    MessageProvider.instance?.clearActiveChat(expectedKey: myKey);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    if (!_scrollController.hasClients) return;
    final target = _scrollController.position.maxScrollExtent;
    if (animate) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  Future<void> _sendMessage({List<Map<String, dynamic>>? attachments, String? textOverride}) async {
    final text = textOverride ?? _messageController.text.trim();
    if (text.isEmpty && (attachments == null || attachments.isEmpty)) return;

    if (textOverride == null) {
      _messageController.clear();
    }
    final messageProvider = Provider.of<MessageProvider>(context, listen: false);

    final ok = await messageProvider.sendMessage(
      receiverId: widget.otherUserId,
      messageText: text,
      consultationId: widget.consultationId,
      caseId: widget.caseId,
      attachments: attachments,
    );

    if (ok) {
      _lastKnownMessageCount = messageProvider.currentMessages.length;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom(animate: true));
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(messageProvider.errorMessage ?? 'Failed to send message'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  final List<_StagedUploadFile> _stagedFiles = [];

  String _getFileTypeLabel(String ext) {
    switch (ext.toLowerCase()) {
      case 'jpg':
      case 'jpeg':
        return 'JPEG Image';
      case 'png':
        return 'PNG Image';
      case 'heic':
        return 'HEIC Image';
      case 'pdf':
        return 'PDF Document';
      case 'doc':
      case 'docx':
        return 'Word Document';
      case 'xls':
      case 'xlsx':
        return 'Excel Spreadsheet';
      case 'ppt':
      case 'pptx':
        return 'PowerPoint';
      case 'txt':
        return 'Text Document';
      case 'csv':
        return 'CSV File';
      case 'zip':
      case 'rar':
      case '7z':
        return 'Archive (ZIP)';
      case 'mp4':
      case 'mov':
      case 'avi':
      case 'mkv':
        return 'Video Recording';
      default:
        return ext.isNotEmpty ? '${ext.toUpperCase()} File' : 'Document';
    }
  }

  Future<List<_StagedUploadFile>> _pickFilesFromDevice() async {
    try {
      debugPrint('[ChatScreen] Launching native file picker (FileType.any)...');
      final List<PlatformFile> pickedFiles = await FilePicker.pickFiles(
        type: FileType.any,
      );

      debugPrint('[ChatScreen] FilePicker returned. File count: ${pickedFiles.length}');
      if (pickedFiles.isEmpty) {
        debugPrint('[ChatScreen] Picker cancelled or no files selected.');
        return [];
      }

      final List<_StagedUploadFile> result = [];
      for (final pf in pickedFiles) {
        debugPrint('[ChatScreen] Processing selected file: name=${pf.name}, path=${pf.path}');
        Uint8List? bytes;

        // Try reading via PlatformFile API
        try {
          bytes = await pf.readAsBytes();
          debugPrint('[ChatScreen] readAsBytes() returned: ${bytes.length} bytes');
        } catch (e) {
          debugPrint('[ChatScreen] Warning: pf.readAsBytes() failed for ${pf.name}: $e');
        }

        // Robust fallback: if bytes is null/empty and filesystem path is available, read directly
        if ((bytes == null || bytes.isEmpty) && pf.path != null && pf.path!.isNotEmpty) {
          try {
            final f = File(pf.path!);
            if (await f.exists()) {
              bytes = await f.readAsBytes();
              debugPrint('[ChatScreen] Fallback read from path successful: ${bytes.length} bytes');
            }
          } catch (e) {
            debugPrint('[ChatScreen] Fallback path read error: $e');
          }
        }

        if (bytes != null && bytes.isNotEmpty) {
          final ext = pf.name.contains('.') ? pf.name.split('.').last.toLowerCase() : '';
          int fileSize = bytes.length;
          try {
            final l = await pf.length();
            if (l > 0) fileSize = l;
          } catch (_) {}

          result.add(_StagedUploadFile(
            name: pf.name,
            size: fileSize,
            bytes: bytes,
            extension: ext,
          ));
          debugPrint('[ChatScreen] Successfully staged: ${pf.name} ($fileSize bytes, ext: $ext, isImage: ${['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'].contains(ext)})');
        } else {
          debugPrint('[ChatScreen] Failed to obtain bytes for: ${pf.name}');
        }
      }
      return result;
    } on Exception catch (e) {
      final msg = e.toString();
      if (msg.contains('already_active') || msg.contains('read_external_storage_denied')) {
        return [];
      }
      debugPrint('[ChatScreen] FilePicker Exception: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('File selection error: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return [];
    } catch (e) {
      debugPrint('[ChatScreen] Unexpected error picking files: $e');
      return [];
    }
  }

  void _showShareFilesDialog() {
    bool isConfirming = false;
    bool isUploadingLocal = false;

    showDialog(
      context: context,
      barrierDismissible: !isUploadingLocal,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            String calcTotalSize() {
              final total = _stagedFiles.fold<int>(0, (sum, f) => sum + f.size);
              if (total < 1048576) return '${(total / 1024).toStringAsFixed(1)} KB';
              return '${(total / 1048576).toStringAsFixed(1)} MB';
            }

            // 1. Uploading State
            if (isUploadingLocal) {
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 20),
                    Text(
                      'Uploading ${_stagedFiles.length} file${_stagedFiles.length > 1 ? "s" : ""}...',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'These files are being saved to server.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              );
            }

            // 2. Confirmation State ("Send N Files?")
            if (isConfirming) {
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                titlePadding: const EdgeInsets.fromLTRB(20, 20, 16, 8),
                contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                title: Row(
                  children: [
                    const Icon(Icons.send_rounded, color: AppColors.primary, size: 22),
                    const SizedBox(width: 10),
                    Text(
                      'Send ${_stagedFiles.length} File${_stagedFiles.length > 1 ? "s" : ""}?',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                content: SizedBox(
                  width: double.maxFinite,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'These files will be shared with your consultation partner.',
                          style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary, height: 1.4),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Total Size:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
                                  Text(calcTotalSize(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                ],
                              ),
                              const Divider(height: 16),
                              for (int i = 0; i < _stagedFiles.length; i++)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      Icon(_getIconForExtension(_stagedFiles[i].extension), size: 16, color: AppColors.primary),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _stagedFiles[i].name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _stagedFiles[i].formattedSize,
                                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => setDialogState(() => isConfirming = false),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: const Text('Send Files'),
                    onPressed: () async {
                      setDialogState(() => isUploadingLocal = true);
                      await _executeUploadAndSend(dialogCtx);
                    },
                  ),
                ],
              );
            }

            // 3. Staged Files Review State ("Selected Files (N)")
            if (_stagedFiles.isNotEmpty) {
              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                titlePadding: const EdgeInsets.fromLTRB(20, 20, 16, 8),
                contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                title: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.attach_file_rounded, color: AppColors.primary, size: 22),
                        const SizedBox(width: 8),
                        Text(
                          'Selected Files (${_stagedFiles.length})',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () {
                        setState(() => _stagedFiles.clear());
                        Navigator.pop(dialogCtx);
                      },
                    ),
                  ],
                ),
                content: SizedBox(
                  width: double.maxFinite,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (int idx = 0; idx < _stagedFiles.length; idx++) ...[
                          if (idx > 0) const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: _stagedFiles[idx].isImage
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.memory(
                                      Uint8List.fromList(_stagedFiles[idx].bytes),
                                      width: 42,
                                      height: 42,
                                      cacheWidth: 126,
                                      cacheHeight: 126,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => CircleAvatar(
                                        radius: 21,
                                        backgroundColor: AppColors.primaryLight,
                                        child: const Icon(Icons.image_rounded, color: AppColors.primary, size: 20),
                                      ),
                                    ),
                                  )
                                : CircleAvatar(
                                    radius: 21,
                                    backgroundColor: AppColors.primaryLight,
                                    child: Icon(_getIconForExtension(_stagedFiles[idx].extension), color: AppColors.primary, size: 20),
                                  ),
                            title: Text(
                              _stagedFiles[idx].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            subtitle: Text(
                              '${_stagedFiles[idx].formattedSize} • ${_getFileTypeLabel(_stagedFiles[idx].extension)}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.remove_circle_outline, color: AppColors.error, size: 20),
                              tooltip: 'Remove file',
                              onPressed: () {
                                setDialogState(() {
                                  _stagedFiles.removeAt(idx);
                                });
                                setState(() {});
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              ),
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('Add More Files', style: TextStyle(fontSize: 12)),
                              onPressed: () async {
                                final more = await _pickFilesFromDevice();
                                if (more.isNotEmpty) {
                                  setDialogState(() {
                                    for (final f in more) {
                                      if (!_stagedFiles.any((existing) => existing.name == f.name)) {
                                        _stagedFiles.add(f);
                                      }
                                    }
                                  });
                                  setState(() {});
                                }
                              },
                            ),
                            const Spacer(),
                            Text(
                              'Total: ${calcTotalSize()}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      setState(() => _stagedFiles.clear());
                      Navigator.pop(dialogCtx);
                    },
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                    onPressed: () => setDialogState(() => isConfirming = true),
                    child: const Text('Continue'),
                  ),
                ],
              );
            }

            // 4. Initial State: Compact "Share Files" Card with ONE "Choose Files from Device" Button
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              titlePadding: const EdgeInsets.fromLTRB(20, 20, 16, 8),
              contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.drive_folder_upload_rounded, color: AppColors.primary, size: 24),
                      SizedBox(width: 10),
                      Text('Share Files', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20, color: AppColors.textMuted),
                    onPressed: () => Navigator.pop(dialogCtx),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Select photos, videos, or documents to share.',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  InkWell(
                    onTap: () async {
                      final picked = await _pickFilesFromDevice();
                      if (picked.isNotEmpty) {
                        setDialogState(() {
                          for (final f in picked) {
                            if (!_stagedFiles.any((existing) => existing.name == f.name)) {
                              _stagedFiles.add(f);
                            }
                          }
                        });
                        setState(() {});
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
                      ),
                      child: const Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: AppColors.primary,
                            child: Icon(Icons.file_copy_rounded, color: Colors.white, size: 22),
                          ),
                          SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Choose Files from Device',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Photos, Videos, PDF, Word and ZIP',
                                  style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.primary),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _executeUploadAndSend(BuildContext dialogCtx) async {
    if (_stagedFiles.isEmpty) return;

    final messageProvider = Provider.of<MessageProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // Ensure fresh auth token
    await authProvider.refreshToken(forceRefresh: true);

    final List<Map<String, dynamic>> uploadedAttachments = [];
    int uploadFailures = 0;

    final contextType = widget.caseId != null ? 'cases' : 'consultations';
    final contextId = widget.caseId != null
        ? '${widget.caseId}'
        : '${widget.consultationId ?? "general"}';

    for (final staged in List<_StagedUploadFile>.from(_stagedFiles)) {
      final att = await messageProvider.uploadFile(
        fileBytes: staged.bytes,
        fileName: staged.name,
        contextType: contextType,
        contextId: contextId,
      );

      if (att != null && att.isNotEmpty) {
        uploadedAttachments.add(att);
      } else {
        uploadFailures++;
      }
    }

    if (uploadedAttachments.isNotEmpty) {
      final accompanyText = _messageController.text.trim();
      _messageController.clear();

      await _sendMessage(
        attachments: uploadedAttachments,
        textOverride: accompanyText.isNotEmpty ? accompanyText : '',
      );
    }

    if (dialogCtx.mounted) {
      Navigator.pop(dialogCtx);
    }

    if (mounted) {
      setState(() => _stagedFiles.clear());
      if (uploadedAttachments.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${uploadedAttachments.length} file${uploadedAttachments.length > 1 ? "s" : ""} uploaded and shared successfully!'),
            backgroundColor: AppColors.success,
          ),
        );
      }
      if (uploadFailures > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$uploadFailures file${uploadFailures > 1 ? "s" : ""} failed to upload. Please verify file format and size.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _showFileOptionsDialog(MessageFileModel file) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 16, 8),
        contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        title: Row(
          children: [
            Icon(_getFileIcon(file), color: _getFileColor(file), size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                file.fileName,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                children: [
                  _buildDetailRow('File Type', file.fileType.isNotEmpty ? file.fileType : 'Document'),
                  const SizedBox(height: 6),
                  _buildDetailRow('File Size', file.formattedFileSize),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (file.isImage)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size.fromHeight(40),
                ),
                icon: const Icon(Icons.visibility_rounded, size: 18),
                label: const Text('View Full Image'),
                onPressed: () {
                  Navigator.pop(dialogCtx);
                  _openImageViewer(file);
                },
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Close')),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.roleLecturer),
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Download / Save'),
            onPressed: () {
              Navigator.pop(dialogCtx);
              _downloadAttachment(file);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
        Flexible(
          child: Text(
            value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  String _resolveAttachmentUrl(MessageFileModel file) {
    String raw = (file.localServeUrl != null && file.localServeUrl!.trim().isNotEmpty)
        ? file.localServeUrl!.trim()
        : file.downloadUrl.trim();

    if (raw.isEmpty && file.localFilePath != null && file.localFilePath!.trim().isNotEmpty) {
      final cleanRel = file.localFilePath!.trim().replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
      raw = '/api/files/$cleanRel';
    }
    if (raw.isEmpty) return '';

    // Normalize any absolute URL pointing to /api/files/... (e.g., stale LAN IP or localhost)
    // back to a relative /api/files/... path so ApiClient routes it to the active server.
    final apiFilesIdx = raw.indexOf('/api/files/');
    if (apiFilesIdx > 0) {
      return raw.substring(apiFilesIdx);
    }
    if (!raw.startsWith('http://') && !raw.startsWith('https://') && !raw.startsWith('/')) {
      return '/api/files/$raw';
    }
    return raw;
  }

  Future<void> _openImageViewer(MessageFileModel file) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final url = _resolveAttachmentUrl(file);

    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File preview unavailable: no download URL')),
      );
      return;
    }

    Future<List<int>> loadImageBytes() async {
      return authProvider.apiClient.getBytes(url);
    }

    Future<List<int>> bytesFuture = loadImageBytes();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return Dialog(
              backgroundColor: Colors.black,
              insetPadding: const EdgeInsets.all(8),
              child: Stack(
                children: [
                  Center(
                    child: FutureBuilder<List<int>>(
                      future: bytesFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const CircularProgressIndicator(color: Colors.white);
                        }
                        if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
                          final err = snapshot.error;
                          final isNotFound = err is ApiException && err.statusCode == 404;
                          final isForbidden = err is ApiException && err.statusCode == 403;
                          final title = isNotFound
                              ? 'File Unavailable'
                              : isForbidden
                                  ? 'Access Denied'
                                  : 'Unable to Load Image';
                          final subtitle = isNotFound
                              ? 'This attachment is no longer available on the server.'
                              : isForbidden
                                  ? 'You do not have permission to view this attachment.'
                                  : 'Please check your internet connection and tap Retry.';
                          return Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.cloud_off_rounded, color: Colors.white54, size: 56),
                                const SizedBox(height: 16),
                                Text(
                                  title,
                                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  subtitle,
                                  style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                                  textAlign: TextAlign.center,
                                ),
                                if (!isNotFound && !isForbidden) ...[
                                  const SizedBox(height: 16),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(color: Colors.white54),
                                    ),
                                    icon: const Icon(Icons.refresh, size: 18),
                                    label: const Text('Retry'),
                                    onPressed: () {
                                      setDialogState(() {
                                        bytesFuture = loadImageBytes();
                                      });
                                    },
                                  ),
                                ],
                              ],
                            ),
                          );
                        }
                        return InteractiveViewer(
                          maxScale: 4.0,
                          child: Image.memory(
                            Uint8List.fromList(snapshot.data!),
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              return const Padding(
                                padding: EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.broken_image_rounded, color: Colors.white54, size: 56),
                                    SizedBox(height: 16),
                                    Text(
                                      'Image Preview Error',
                                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                                      textAlign: TextAlign.center,
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      'The image format could not be decoded.',
                                      style: TextStyle(color: Colors.white60, fontSize: 13),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Download / Save',
                          icon: const Icon(Icons.download_rounded, color: Colors.white, size: 24),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _downloadAttachment(file);
                          },
                        ),
                        IconButton(
                          tooltip: 'Close',
                          icon: const Icon(Icons.close, color: Colors.white, size: 26),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _downloadAttachment(MessageFileModel file) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final url = _resolveAttachmentUrl(file);

    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File download unavailable: no download URL')),
      );
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Downloading ${file.fileName}...'),
        duration: const Duration(seconds: 2),
      ),
    );

    try {
      final bytes = await authProvider.apiClient.getBytes(
        url,
        queryParams: const {'download': '1'},
      );
      if (bytes.isEmpty) throw Exception('Empty file downloaded');

      final savedPath = await triggerFileDownload(
        bytes,
        file.fileName,
        mimeType: file.fileType,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        if (savedPath != null && savedPath.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${file.fileName} saved to $savedPath'),
              backgroundColor: AppColors.success,
              duration: const Duration(seconds: 4),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not save ${file.fileName} to device storage.'),
              backgroundColor: AppColors.error,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        final errStr = e.toString();
        final isNotFound = (e is ApiException && e.statusCode == 404) ||
            errStr.contains('404') ||
            errStr.contains('NOT_FOUND');
        final isForbidden = (e is ApiException && e.statusCode == 403);
        final message = isNotFound
            ? 'This attachment is no longer available on the server.'
            : isForbidden
                ? 'You do not have permission to download this attachment.'
                : 'Download failed. Please check your internet connection and try again.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  IconData _getIconForExtension(String ext) {
    switch (ext.toLowerCase()) {
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'doc':
      case 'docx':
        return Icons.description_rounded;
      case 'png':
      case 'jpg':
      case 'jpeg':
      case 'gif':
        return Icons.image_rounded;
      case 'mp4':
      case 'mov':
      case 'avi':
        return Icons.video_file_rounded;
      case 'zip':
      case 'rar':
      case '7z':
        return Icons.folder_zip_rounded;
      case 'xlsx':
      case 'xls':
      case 'csv':
        return Icons.table_chart_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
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

  String _formatChatTime(String raw) {
    if (raw.isEmpty) return '';
    try {
      final normalized = raw.trim().replaceFirst(' ', 'T');
      final hasTz = normalized.endsWith('Z') ||
          RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(normalized);
      final dt = DateTime.parse(hasTz ? normalized : '${normalized}Z').toLocal();
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    } catch (_) {
      return raw.length >= 16 ? raw.substring(11, 16) : raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final messageProvider = Provider.of<MessageProvider>(context);
    final currentUserId = authProvider.currentUser?.id ?? 0;
    final messages = messageProvider.currentMessages;

    final isLecturerOther = widget.otherUserRole.toUpperCase() == 'LECTURER';
    final roleColor = isLecturerOther ? AppColors.roleLecturer : AppColors.roleStudent;

    // Avoid duplicate academic title (e.g. "Dr. Dr. Tan" -> "Dr. Tan")
    final String displayTitle;
    final title = widget.otherUserTitle?.trim();
    final name = widget.otherUserName.trim();
    if (title != null && title.isNotEmpty) {
      if (name.toLowerCase().startsWith(title.toLowerCase())) {
        displayTitle = name;
      } else {
        displayTitle = '$title $name';
      }
    } else {
      displayTitle = name;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: roleColor.withValues(alpha: 0.15),
              child: Icon(
                Icons.person,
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
          // Compact Context Card
          if (widget.caseId != null)
            InkWell(
              onTap: () {
                // Tapping returns to case details screen
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: AppColors.primaryLight.withValues(alpha: 0.45),
                child: Row(
                  children: [
                    const Icon(
                      Icons.folder_shared_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Consultation Case: ${widget.contextTitle ?? "Case #${widget.caseId}"}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (widget.caseStatus != null && widget.caseStatus!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                'Status: ${widget.caseStatus!.replaceAll('_', ' ')}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, size: 12, color: AppColors.primary),
                  ],
                ),
              ),
            )
          else if (widget.consultationId != null || widget.contextTitle != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: AppColors.primaryLight,
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.contextTitle ?? 'Consultation #${widget.consultationId}',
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
            child: (messageProvider.isLoadingMessages && messages.isEmpty)
                ? const Center(child: CircularProgressIndicator())
                : messages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.chat_bubble_outline, size: 54, color: AppColors.textMuted.withValues(alpha: 0.5)),
                            const SizedBox(height: 12),
                            const Text('No messages yet', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 6),
                            Text(
                              widget.caseId != null
                                  ? 'Start discussing this consultation case.'
                                  : 'Send a message or share consultation documents below.',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                            ),
                          ],
                        ),
                      )
                    : Builder(
                        builder: (context) {
                          // Auto-scroll when a new message arrives via FCM push while user is near bottom
                          if (_hasCompletedInitialScroll && messages.length > _lastKnownMessageCount) {
                            final shouldAutoScroll = _isNearBottom() ||
                                (messages.isNotEmpty && messages.last.senderId == currentUserId);
                            _lastKnownMessageCount = messages.length;
                            if (shouldAutoScroll) {
                              WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom(animate: true));
                            }
                          } else if (!_hasCompletedInitialScroll && messages.isNotEmpty) {
                            WidgetsBinding.instance.addPostFrameCallback((_) => _performInitialScroll());
                          }

                          return SingleChildScrollView(
                            controller: _scrollController,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: messages.map((msg) {
                                final isMe = msg.senderId == currentUserId;
                                final showUnreadDivider =
                                    _initialFirstUnreadId != null && msg.id == _initialFirstUnreadId;

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    if (showUnreadDivider)
                                      Container(
                                        key: _unreadDividerKey,
                                        margin: const EdgeInsets.only(top: 4, bottom: 14),
                                        child: Row(
                                          children: [
                                            Expanded(child: Divider(color: AppColors.primary.withValues(alpha: 0.35))),
                                            Container(
                                              margin: const EdgeInsets.symmetric(horizontal: 10),
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: AppColors.primaryLight,
                                                borderRadius: BorderRadius.circular(14),
                                                border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
                                              ),
                                              child: Text(
                                                '$_initialUnreadCount Unread ${_initialUnreadCount == 1 ? "Message" : "Messages"}',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                            ),
                                            Expanded(child: Divider(color: AppColors.primary.withValues(alpha: 0.35))),
                                          ],
                                        ),
                                      ),
                                    Align(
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
                                                  _formatChatTime(msg.createdAt),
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
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          );
                        },
                      ),
          ),

          // Bottom Input Bar
          Builder(builder: (context) {
            final isCaseClosed = widget.caseStatus?.toUpperCase() == 'CLOSED';
            return SafeArea(
              top: false,
              child: isCaseClosed
                  ? Container(
                      color: const Color(0xFFF1F5F9),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.lock_outline, size: 16, color: AppColors.textMuted),
                          SizedBox(width: 8),
                          Text(
                            'This case is closed. No new messages can be sent.',
                            style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    )
                  : Container(
                      color: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          // Attach Document Button
                          IconButton(
                            icon: const Icon(Icons.attach_file, color: AppColors.primary),
                            tooltip: 'Share Files',
                            onPressed: _showShareFilesDialog,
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
            );
          }),
        ],
      ),
    );
  }
}
