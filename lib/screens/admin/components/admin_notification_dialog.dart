import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/utils/date_time_helper.dart';
import '../../../models/notification_model.dart';
import '../../../providers/notification_provider.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/profile_provider.dart';
import 'admin_consultation_detail_modal.dart';
import 'admin_case_detail_modal.dart';
import 'admin_user_detail_modal.dart';
import 'admin_toast.dart';

/// Compact, robust notification dialog card for the Admin Portal.
/// Supports MySQL-backed persistence, real-time unread count updates,
/// optional notification sound toggle, and click-to-navigate flows.
class AdminNotificationDialog extends StatelessWidget {
  final ValueChanged<int>? onNavigate;

  const AdminNotificationDialog({super.key, this.onNavigate});

  static Future<void> show(BuildContext context, {ValueChanged<int>? onNavigate}) {
    final notifProv = Provider.of<NotificationProvider>(context, listen: false);
    notifProv.fetchNotifications(silent: notifProv.notifications.isNotEmpty);

    return showDialog(
      context: context,
      barrierColor: Colors.black26,
      builder: (ctx) => AdminNotificationDialog(onNavigate: onNavigate),
    );
  }

  void _handleNotificationClick(BuildContext context, NotificationModel notif, NotificationProvider prov) {
    if (!notif.isRead) {
      prov.markAsRead(notif.id);
    }

    final type = notif.type.toUpperCase();
    final refType = (notif.referenceType ?? '').toLowerCase();
    final refId = notif.referenceId;

    // Capture root navigator context BEFORE popping this dialog so async modals still have a mounted context
    final rootContext = Navigator.of(context, rootNavigator: true).context;
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    final profileProv = Provider.of<ProfileProvider>(context, listen: false);

    Navigator.pop(context);

    // Navigate to corresponding Admin tab & show detailed information modal:
    // 0: Dashboard, 1: Users, 2: Consultations, 3: Cases, 4: Feedback, 5: Analytics
    if (type == 'BOOKING' || type == 'ATTENDANCE' || refType == 'consultation') {
      onNavigate?.call(2);
      if (refId != null && refId > 0) {
        final found = adminProv.consultations.cast<Map<String, dynamic>>().firstWhere(
          (c) => c['id'] == refId,
          orElse: () => <String, dynamic>{},
        );
        if (found.isNotEmpty) {
          AdminConsultationDetailModal.show(rootContext, found);
        } else {
          adminProv.fetchConsultations(silent: true).then((_) {
            if (!rootContext.mounted) return;
            final f = adminProv.consultations.cast<Map<String, dynamic>>().firstWhere(
              (c) => c['id'] == refId,
              orElse: () => <String, dynamic>{},
            );
            if (f.isNotEmpty) {
              AdminConsultationDetailModal.show(rootContext, f);
            }
          });
        }
      }
    } else if (type == 'CASE' || refType == 'case') {
      onNavigate?.call(3);
      if (refId != null && refId > 0) {
        final targetNum = 'CAS${refId.toString().padLeft(5, '0')}';
        final found = adminProv.cases.cast<Map<String, dynamic>>().firstWhere(
          (c) => c['id'] == refId || c['case_number'] == targetNum,
          orElse: () => <String, dynamic>{},
        );
        if (found.isNotEmpty) {
          AdminCaseDetailModal.show(rootContext, found);
        } else {
          adminProv.fetchCases(silent: true).then((_) {
            if (!rootContext.mounted) return;
            final f = adminProv.cases.cast<Map<String, dynamic>>().firstWhere(
              (c) => c['id'] == refId || c['case_number'] == targetNum,
              orElse: () => <String, dynamic>{},
            );
            if (f.isNotEmpty) {
              AdminCaseDetailModal.show(rootContext, f);
            }
          });
        }
      }
    } else if (refType == 'feedback') {
      onNavigate?.call(4);
      if (refId != null && refId > 0) {
        final found = adminProv.feedbackList.cast<Map<String, dynamic>>().firstWhere(
          (fb) => fb['id'] == refId,
          orElse: () => <String, dynamic>{},
        );
        if (found.isNotEmpty) {
          _showFeedbackDetailModal(rootContext, found);
        } else {
          adminProv.fetchFeedback(silent: true).then((_) {
            if (!rootContext.mounted) return;
            final fb = adminProv.feedbackList.cast<Map<String, dynamic>>().firstWhere(
              (fb) => fb['id'] == refId,
              orElse: () => <String, dynamic>{},
            );
            if (fb.isNotEmpty) _showFeedbackDetailModal(rootContext, fb);
          });
        }
      }
    } else if (refType == 'user' || refType == 'lecturer_approval' || refType == 'student' || refType == 'directory') {
      onNavigate?.call(1);
      if (refId != null && refId > 0) {
        final found = profileProv.adminUsers.cast<Map<String, dynamic>>().firstWhere(
          (u) => u['id'] == refId,
          orElse: () => <String, dynamic>{},
        );
        if (found.isNotEmpty) {
          AdminUserDetailModal.show(rootContext, user: found);
        }
      }
    }
  }

  void _showFeedbackDetailModal(BuildContext context, Map<String, dynamic> f) {
    final int rating = f['rating'] is num ? (f['rating'] as num).toInt() : int.tryParse(f['rating']?.toString() ?? '5') ?? 5;
    final ratingColor = rating >= 4 ? const Color(0xFFD97706) : (rating >= 3 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444));
    final ratingBg = rating >= 4 ? const Color(0xFFFEF3C7) : (rating >= 3 ? const Color(0xFFFFFBEB) : const Color(0xFFFEE2E2));
    final ratingBorder = rating >= 4 ? const Color(0xFFFDE68A) : (rating >= 3 ? const Color(0xFFFCD34D) : const Color(0xFFFECACA));
    final double ratingDouble = f['rating'] is num ? (f['rating'] as num).toDouble() : double.tryParse(f['rating']?.toString() ?? '5') ?? 5.0;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(22, 20, 16, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 22),
        actionsPadding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Icon(Icons.star_rounded, color: Color(0xFFD97706), size: 22),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Text('Feedback & Rating Details', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close_rounded, size: 20, color: Color(0xFF94A3B8)),
              splashRadius: 18,
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      _buildFbRow('Consultation', f['consultation_title'] ?? '—'),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      _buildFbRow('Student', '${f['student_name'] ?? '—'} (${f['student_id'] ?? f['student_id_number'] ?? '—'})'),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      _buildFbRow('Lecturer', f['lecturer_name'] ?? '—'),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      _buildFbRow('Submitted Date', AppDateTimeHelper.formatLocalDate(f['created_at']?.toString())),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: ratingBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ratingBorder),
                  ),
                  child: Row(
                    children: [
                      Text(
                        'Given Rating',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ratingColor),
                      ),
                      const Spacer(),
                      Row(
                        children: List.generate(5, (i) => Icon(
                          i < rating ? Icons.star_rounded : Icons.star_outline_rounded,
                          size: 20,
                          color: const Color(0xFFD97706),
                        )),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${ratingDouble.toStringAsFixed(1)} / 5.0',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: ratingColor),
                      ),
                    ],
                  ),
                ),
                if ((f['comments'] ?? f['comment']) != null && (f['comments'] ?? f['comment']).toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text('Student Comments:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155))),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.only(
                        topRight: Radius.circular(8), bottomRight: Radius.circular(8),
                        topLeft: Radius.circular(2), bottomLeft: Radius.circular(2),
                      ),
                      border: Border(
                        left: BorderSide(color: Color(0xFFD97706), width: 3.5),
                        top: BorderSide(color: Color(0xFFE2E8F0)),
                        right: BorderSide(color: Color(0xFFE2E8F0)),
                        bottom: BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    child: Text(
                      (f['comments'] ?? f['comment']).toString(),
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.45),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD97706),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              elevation: 0,
            ),
            child: const Text('Close', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildFbRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notifProv = Provider.of<NotificationProvider>(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 440,
          constraints: const BoxConstraints(
            minWidth: 360,
            maxWidth: 440,
            minHeight: 320,
            maxHeight: 540,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ─── Header ─────────────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: const Icon(
                        Icons.notifications_active_rounded,
                        color: Color(0xFF2563EB),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Notifications',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'System and activity updates',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (notifProv.unreadCount > 0)
                      TextButton.icon(
                        onPressed: () async {
                          await notifProv.markAllAsRead();
                        },
                        icon: const Icon(Icons.done_all_rounded, size: 14),
                        label: const Text('Mark all read', style: TextStyle(fontSize: 11.5)),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF2563EB),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        ),
                      ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF94A3B8)),
                      tooltip: 'Close',
                      splashRadius: 16,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),

              // ─── Sound Preference Toggle Toolbar ────────────────────────────────
              Container(
                color: const Color(0xFFF8FAFC),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      notifProv.isSoundEnabled
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      size: 15,
                      color: notifProv.isSoundEnabled
                          ? const Color(0xFF059669)
                          : const Color(0xFF94A3B8),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Notification Sound',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      notifProv.isSoundEnabled ? 'On' : 'Off',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: notifProv.isSoundEnabled
                            ? const Color(0xFF059669)
                            : const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Transform.scale(
                      scale: 0.72,
                      child: Switch.adaptive(
                        value: notifProv.isSoundEnabled,
                        activeTrackColor: const Color(0xFF059669),
                        onChanged: (val) async {
                          await notifProv.setSoundEnabled(val);
                          if (val && context.mounted) {
                            AdminToast.showSuccess(
                              context,
                              'Notification chime enabled for incoming activity.',
                              title: 'Sound Enabled',
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),

              // ─── Body Content ───────────────────────────────────────────────────
              Flexible(
                child: _buildBody(context, notifProv),
              ),

              // ─── Footer ─────────────────────────────────────────────────────────
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      notifProv.notifications.isNotEmpty
                          ? '${notifProv.notifications.length} update(s)'
                          : 'UniConsult Admin',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                    ),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF475569),
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      child: const Text('Close', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, NotificationProvider prov) {
    if (prov.isLoading && prov.notifications.isEmpty) {
      return Container(
        height: 220,
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFF2563EB)),
            ),
            SizedBox(height: 12),
            Text(
              'Loading notifications...',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
          ],
        ),
      );
    }

    if (prov.errorMessage != null && prov.notifications.isEmpty) {
      return Container(
        height: 220,
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: Color(0xFFFEF2F2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.error_outline_rounded, size: 28, color: Color(0xFFDC2626)),
            ),
            const SizedBox(height: 10),
            const Text(
              'Unable to load notifications',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 4),
            Text(
              prov.errorMessage ?? 'Please check your connection and try again.',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => prov.fetchNotifications(),
              icon: const Icon(Icons.refresh_rounded, size: 14),
              label: const Text('Try Again', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      );
    }

    if (prov.notifications.isEmpty) {
      return Container(
        height: 240,
        padding: const EdgeInsets.all(28),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Center(
                child: Icon(Icons.notifications_none_rounded, size: 26, color: Color(0xFF64748B)),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'No notifications yet',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Important updates about consultations, cases, and accounts will appear here.',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF64748B),
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: prov.notifications.length,
      separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
      itemBuilder: (context, index) {
        final notif = prov.notifications[index];
        final isUnread = !notif.isRead;

        return InkWell(
          onTap: () => _handleNotificationClick(context, notif, prov),
          child: Container(
            color: isUnread ? const Color(0xFFF0FDF4).withValues(alpha: 0.6) : Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildNotifBadge(notif.type),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notif.title,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isUnread ? FontWeight.bold : FontWeight.w600,
                                color: const Color(0xFF0F172A),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isUnread) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: Color(0xFF059669),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        notif.body,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF475569),
                          height: 1.35,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatTime(notif.createdAt),
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFF94A3B8),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: Color(0xFFCBD5E1),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNotifBadge(String type) {
    IconData icon;
    Color iconColor;
    Color bgColor;

    switch (type.toUpperCase()) {
      case 'BOOKING':
        icon = Icons.event_available_rounded;
        iconColor = const Color(0xFF2563EB);
        bgColor = const Color(0xFFEFF6FF);
        break;
      case 'CASE':
        icon = Icons.folder_special_rounded;
        iconColor = const Color(0xFF7C3AED);
        bgColor = const Color(0xFFF5F3FF);
        break;
      case 'DIRECTORY':
        icon = Icons.school_rounded;
        iconColor = const Color(0xFF059669);
        bgColor = const Color(0xFFECFDF5);
        break;
      case 'SECURITY':
        icon = Icons.verified_user_rounded;
        iconColor = const Color(0xFFD97706);
        bgColor = const Color(0xFFFFFBEB);
        break;
      case 'FEEDBACK':
        icon = Icons.star_rounded;
        iconColor = const Color(0xFFF59E0B);
        bgColor = const Color(0xFFFEF3C7);
        break;
      default:
        icon = Icons.info_outline_rounded;
        iconColor = const Color(0xFF059669);
        bgColor = const Color(0xFFECFDF5);
    }

    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: Icon(icon, size: 16, color: iconColor),
      ),
    );
  }

  String _formatTime(String? raw) {
    return AppDateTimeHelper.formatLocalDateTime(raw, fallback: 'Recent');
  }
}
