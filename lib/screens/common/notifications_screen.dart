import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/notification_model.dart';
import '../../providers/notification_provider.dart';
import 'waiting_list_screen.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<NotificationProvider>(context, listen: false).fetchNotifications();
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

  void _handleNotificationTap(NotificationModel notif) {
    final provider = Provider.of<NotificationProvider>(context, listen: false);
    if (!notif.isRead) {
      provider.markAsRead(notif.id);
    }

    if (notif.type == 'WAITING_LIST') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const WaitingListScreen()));
    }
  }

  void _showTestNotificationDialog() {
    final titleCtrl = TextEditingController(text: 'Consultation Reminder');
    final bodyCtrl = TextEditingController(text: 'Your upcoming consultation session starts in 15 minutes.');
    String selectedType = 'BOOKING';

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(builder: (ctx, setDlg) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.add_alert_rounded, color: AppColors.primary),
              SizedBox(width: 8),
              Text('Send Test Notification', style: TextStyle(fontSize: 16)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Type', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                  items: const [
                    DropdownMenuItem(value: 'BOOKING', child: Text('Consultation Booking')),
                    DropdownMenuItem(value: 'CASE', child: Text('Case Management Follow-up')),
                    DropdownMenuItem(value: 'MESSAGE', child: Text('New Message Received')),
                    DropdownMenuItem(value: 'WAITING_LIST', child: Text('Waiting List Slot Available')),
                    DropdownMenuItem(value: 'ATTENDANCE', child: Text('Attendance Recorded')),
                    DropdownMenuItem(value: 'SYSTEM', child: Text('System Announcement')),
                  ],
                  onChanged: (val) => setDlg(() => selectedType = val ?? selectedType),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Notification Title'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: bodyCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Notification Message'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final title = titleCtrl.text.trim();
                final body = bodyCtrl.text.trim();
                if (title.isEmpty || body.isEmpty) return;

                Navigator.pop(dialogCtx);
                final prov = Provider.of<NotificationProvider>(context, listen: false);
                await prov.triggerTestNotification(
                  title: title,
                  body: body,
                  type: selectedType,
                );
              },
              child: const Text('Trigger Alert'),
            ),
          ],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<NotificationProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications & Alerts'),
        actions: [
          IconButton(
            tooltip: 'Trigger Test Alert',
            icon: const Icon(Icons.notification_add_outlined),
            onPressed: _showTestNotificationDialog,
          ),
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
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildNotificationList(provider.notifications),
                _buildNotificationList(provider.unreadNotifications),
              ],
            ),
    );
  }

  Widget _buildNotificationList(List<NotificationModel> list) {
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.notifications_off_outlined, size: 64, color: AppColors.textMuted.withValues(alpha: 0.5)),
              const SizedBox(height: 16),
              const Text('No Notifications', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text(
                'You will receive instant alerts for new consultation requests, attendance updates, queue openings, and messages.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.5),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: list.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = list[index];
        final typeColor = _getTypeColor(item.type);
        final typeIcon = _getTypeIcon(item.type);

        return Card(
          elevation: item.isRead ? 0 : 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: item.isRead ? AppColors.cardBorder : typeColor.withValues(alpha: 0.4),
              width: item.isRead ? 1 : 1.5,
            ),
          ),
          color: item.isRead ? Colors.white : typeColor.withValues(alpha: 0.04),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _handleNotificationTap(item),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Icon Avatar
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: typeColor.withValues(alpha: 0.12),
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
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                            const Spacer(),
                            if (!item.isRead)
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: typeColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: item.isRead ? FontWeight.w600 : FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.body,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        if (item.createdAt != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            item.createdAt!.length >= 16 ? item.createdAt!.substring(0, 16) : item.createdAt!,
                            style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
