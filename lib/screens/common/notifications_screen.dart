import 'package:intl/intl.dart';
import '../../models/user_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/notification_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/message_provider.dart';
import '../../models/message_models.dart';
import '../student/student_consultations_screen.dart';
import '../student/student_cases_screen.dart';
import '../lecturer/lecturer_consultations_screen.dart';
import '../lecturer/lecturer_cases_screen.dart';
import 'waiting_list_screen.dart';
import 'case_detail_screen.dart';
import 'conversations_screen.dart';
import 'chat_screen.dart';
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final prov = Provider.of<NotificationProvider>(context, listen: false);
      prov.fetchNotifications(silent: prov.notifications.isNotEmpty);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Color _getTypeColor(String type) {
    switch (type.toUpperCase()) {
      case 'BOOKING':
        return const Color(0xFF2563EB); // Blue
      case 'CASE':
        return const Color(0xFF7C3AED); // Purple
      case 'MESSAGE':
        return const Color(0xFF059669); // Emerald Green
      case 'WAITING_LIST':
        return const Color(0xFFD97706); // Amber
      case 'ATTENDANCE':
        return const Color(0xFF0284C7); // Sky
      case 'SYSTEM':
      default:
        return const Color(0xFF64748B); // Slate
    }
  }

  IconData _getTypeIcon(String type) {
    switch (type.toUpperCase()) {
      case 'BOOKING':
        return Icons.event_available_rounded;
      case 'CASE':
        return Icons.folder_special_rounded;
      case 'MESSAGE':
        return Icons.chat_bubble_outline_rounded;
      case 'WAITING_LIST':
        return Icons.hourglass_top_rounded;
      case 'ATTENDANCE':
        return Icons.fact_check_outlined;
      case 'SYSTEM':
      default:
        return Icons.notifications_none_rounded;
    }
  }

  String _formatTimestamp(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    try {
      final normalized = raw.trim().replaceFirst(' ', 'T');
      final hasTz = normalized.endsWith('Z') ||
          RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(normalized);
      final dt = DateTime.parse(hasTz ? normalized : '${normalized}Z').toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);

      if (diff.inSeconds < 60) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays == 1) return 'Yesterday';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return DateFormat('d MMM yyyy').format(dt);
    } catch (_) {
      return raw.length >= 16 ? raw.substring(0, 16) : raw;
    }
  }

  Future<void> _handleNotificationTap(NotificationModel notif) async {
    final provider = Provider.of<NotificationProvider>(context, listen: false);
    if (!notif.isRead) {
      provider.markAsRead(notif.id);
    }

    if (notif.type == 'WAITING_LIST') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const WaitingListScreen()));
    } else if (notif.type == 'BOOKING' || notif.type == 'ATTENDANCE') {
      final role = Provider.of<AuthProvider>(context, listen: false).currentUser?.role;
      final refId = notif.referenceId;
      if (role == UserRole.student) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => StudentConsultationsScreen(initialConsultationId: refId)));
      } else {
        Navigator.push(context, MaterialPageRoute(builder: (_) => LecturerConsultationsScreen(initialConsultationId: refId)));
      }
    } else if (notif.type == 'CASE') {
      final role = Provider.of<AuthProvider>(context, listen: false).currentUser?.role;
      if (notif.referenceId != null && notif.referenceId! > 0) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CaseDetailScreen(
              caseId: notif.referenceId!,
              isLecturer: role == UserRole.lecturer,
            ),
          ),
        );
      } else if (role == UserRole.student) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const StudentCasesScreen()));
      } else {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const LecturerCasesScreen()));
      }
    } else if (notif.type == 'MESSAGE') {
      final msgProvider = Provider.of<MessageProvider>(context, listen: false);
      await msgProvider.fetchConversations(silent: msgProvider.conversations.isNotEmpty);

      ConversationModel? findMatch() {
        ConversationModel? matched;
        final refType = (notif.referenceType ?? '').toLowerCase();
        if (refType == 'case' && notif.referenceId != null) {
          matched = msgProvider.conversations.where((c) => c.caseId == notif.referenceId).firstOrNull;
          return matched;
        } else if (refType == 'consultation' && notif.referenceId != null) {
          matched = msgProvider.conversations.where((c) => c.consultationId == notif.referenceId).firstOrNull;
          return matched;
        }

        String senderName = notif.title
            .replaceAll(RegExp(r'^New Message\s*(from|—|-)\s*', caseSensitive: false), '')
            .trim()
            .toLowerCase();
        if ((senderName.isEmpty || notif.title.contains('—')) &&
            notif.body.contains(':') &&
            !notif.body.toLowerCase().startsWith('shared file:')) {
          senderName = notif.body.split(':')[0].trim().toLowerCase();
        }
        if (senderName.isNotEmpty) {
          final nameMatches = msgProvider.conversations.where((c) {
            final cName = c.otherUserName.toLowerCase();
            return cName.contains(senderName) || senderName.contains(cName);
          }).toList();
          if (nameMatches.isNotEmpty) {
            if (refType == 'message') {
              matched = nameMatches.where((c) => c.caseId == null && c.consultationId == null).firstOrNull ?? nameMatches.first;
            } else {
              matched = nameMatches.first;
            }
          }
        }
        return matched;
      }

      final ConversationModel? matchedConv = findMatch();

      if (!mounted) return;

      if (matchedConv != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              otherUserId: matchedConv!.otherUserId,
              otherUserName: matchedConv.otherUserName,
              otherUserTitle: matchedConv.otherUserTitle,
              otherUserRole: matchedConv.otherUserRole,
              otherUserDepartment: matchedConv.otherUserDepartment,
              consultationId: matchedConv.consultationId,
              caseId: matchedConv.caseId,
              contextTitle: matchedConv.caseTitle ?? matchedConv.consultationTitle,
              caseStatus: matchedConv.caseStatus,
            ),
          ),
        );
      } else {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const ConversationsScreen()));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<NotificationProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (provider.unreadCount > 0)
            IconButton(
              tooltip: 'Mark all as read',
              icon: const Icon(Icons.done_all_rounded),
              onPressed: () => provider.markAllAsRead(),
            ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => provider.fetchNotifications(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          tabs: [
            Tab(text: 'All (${provider.notifications.length})'),
            Tab(text: 'Unread (${provider.unreadCount})'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildNotificationList(
            provider.notifications,
            isLoading: provider.isLoading,
            errorMessage: provider.errorMessage,
            onRetry: () => provider.fetchNotifications(),
            tabKey: const PageStorageKey('all'),
            emptyTitle: 'No notifications yet',
            emptySubtitle: 'Updates about your consultations and cases will appear here.',
          ),
          _buildNotificationList(
            provider.unreadNotifications,
            isLoading: provider.isLoading,
            errorMessage: provider.errorMessage,
            onRetry: () => provider.fetchNotifications(),
            tabKey: const PageStorageKey('unread'),
            emptyTitle: "You're all caught up!",
            emptySubtitle: 'You have no unread notifications.',
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationList(
    List<NotificationModel> list, {
    bool isLoading = false,
    String? errorMessage,
    VoidCallback? onRetry,
    PageStorageKey? tabKey,
    String emptyTitle = 'No notifications',
    String emptySubtitle = 'You are all caught up! New updates and appointment alerts will appear here.',
  }) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Error state with Retry button — shown only when errorMessage is set
    if (errorMessage != null && errorMessage.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.wifi_off_rounded, size: 56, color: Colors.red.shade300),
              const SizedBox(height: 16),
              const Text(
                'Failed to load notifications',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Please check your connection and try again.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.notifications_off_outlined, size: 64, color: AppColors.textMuted.withValues(alpha: 0.5)),
              const SizedBox(height: 16),
              Text(emptyTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(
                emptySubtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.5),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      key: tabKey,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: list.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = list[index];
        final typeColor = _getTypeColor(item.type);
        final typeIcon = _getTypeIcon(item.type);

        final isUnread = !item.isRead;
        final cardBg = isUnread ? const Color(0xFFF0F7FF) : Colors.white;
        final borderColor = isUnread ? const Color(0xFFBFDBFE) : const Color(0xFFE2E8F0);

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: 1,
            ),
            boxShadow: isUnread
                ? [
                    BoxShadow(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _handleNotificationTap(item),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isUnread)
                      Container(
                        width: 4,
                        height: 74,
                        color: const Color(0xFF2563EB),
                      ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Icon Avatar
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: typeColor.withValues(alpha: isUnread ? 0.15 : 0.08),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(typeIcon, color: typeColor, size: 20),
                            ),
                            const SizedBox(width: 12),

                            // Notification Content
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: typeColor.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          item.type,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: typeColor,
                                          ),
                                        ),
                                      ),
                                      if (isUnread) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF2563EB),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ],
                                      const Spacer(),
                                      Text(
                                        _formatTimestamp(item.createdAt),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: isUnread ? const Color(0xFF2563EB) : AppColors.textMuted,
                                          fontWeight: isUnread ? FontWeight.w600 : FontWeight.normal,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    item.title,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: isUnread ? FontWeight.bold : FontWeight.w500,
                                      color: isUnread ? const Color(0xFF0F172A) : const Color(0xFF475569),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.body,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: isUnread ? const Color(0xFF1E293B) : const Color(0xFF64748B),
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
