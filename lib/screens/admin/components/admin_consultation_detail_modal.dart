import 'package:flutter/material.dart';
import '../../../core/utils/name_formatter.dart';
import 'admin_status_badge.dart';

class AdminConsultationDetailModal extends StatelessWidget {
  final Map<String, dynamic> consultation;

  const AdminConsultationDetailModal({
    super.key,
    required this.consultation,
  });

  static Future<void> show(BuildContext context, Map<String, dynamic> consultation) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AdminConsultationDetailModal(consultation: consultation),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = consultation;
    final status = (c['status'] ?? 'PENDING').toString().toUpperCase();
    final attendanceStatus = (c['attendance_status'] ?? '').toString();
    final mode = (c['mode'] ?? 'PHYSICAL').toString().toUpperCase();
    final venueOrLink = (c['meeting_link_or_venue'] ?? 'TBD').toString();
    final studentId = c['student_id_number'] ?? c['student_id'] ?? 'N/A';
    final program = (c['program'] ?? 'N/A').toString();
    final faculty = (c['faculty'] ?? '').toString();

    return AlertDialog(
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
              gradient: const LinearGradient(
                colors: [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF93C5FD)),
            ),
            child: const Icon(Icons.event_note_rounded, color: Color(0xFF2563EB), size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Consultation #${c['id']}',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(width: 10),
                    AdminStatusBadge(status: status),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  c['title'] ?? 'General Consultation',
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded, size: 20, color: Color(0xFF94A3B8)),
            splashRadius: 18,
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),

              // Section 1: Participants (Student & Lecturer)
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Student row
                    _buildRow(
                      label: 'Student',
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(Icons.school_rounded, size: 14, color: Color(0xFF2563EB)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              c['student_name'] ?? '—',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: Text(
                              '$studentId',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),

                    // Program row
                    _buildRow(
                      label: 'Program',
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Text(
                              program,
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                            ),
                          ),
                          if (faculty.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Text('• $faculty', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                          ],
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),

                    // Lecturer row
                    _buildRow(
                      label: 'Lecturer',
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF5F3FF),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(Icons.person_rounded, size: 14, color: Color(0xFF7C3AED)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              NameFormatter.formatLecturerName(title: c['lecturer_title'], fullName: c['lecturer_name']),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),

                    // Department row
                    _buildRow(
                      label: 'Department',
                      child: Text(
                        c['department'] ?? 'Computer Science',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: Color(0xFF475569)),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Section 2: Session Schedule & Status Card
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildRow(
                      label: 'Date & Time',
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Icon(Icons.calendar_month_rounded, size: 14, color: Color(0xFF059669)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${c['consultation_date']} at ${c['start_time']} - ${c['end_time']}',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),

                    _buildRow(
                      label: 'Category',
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Text(
                          c['category_name'] ?? 'General Academic',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1D4ED8)),
                        ),
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),

                    _buildRow(
                      label: 'Mode',
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: mode == 'ONLINE' ? const Color(0xFFEFF6FF) : const Color(0xFFF5F3FF),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Icon(
                              mode == 'ONLINE' ? Icons.videocam_rounded : Icons.location_on_rounded,
                              size: 14,
                              color: mode == 'ONLINE' ? const Color(0xFF2563EB) : const Color(0xFF7C3AED),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$mode ($venueOrLink)',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: mode == 'ONLINE' ? const Color(0xFF1D4ED8) : const Color(0xFF6D28D9),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),

                    _buildRow(
                      label: 'Attendance',
                      child: _buildAttendanceBadge(attendanceStatus),
                    ),
                    if (c['case_number'] != null) ...[
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      _buildRow(
                        label: 'Linked Case',
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFDF4FF),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFF0ABFC)),
                          ),
                          child: Text(
                            '${c['case_number']} (${c['case_status'] ?? 'OPEN'})',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFC026D3)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              if (c['description'] != null && c['description'].toString().trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Student Notes / Topic Description:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(8),
                      bottomRight: Radius.circular(8),
                      topLeft: Radius.circular(2),
                      bottomLeft: Radius.circular(2),
                    ),
                    border: const Border(
                      left: BorderSide(color: Color(0xFF3B82F6), width: 3.5),
                      top: BorderSide(color: Color(0xFFE2E8F0)),
                      right: BorderSide(color: Color(0xFFE2E8F0)),
                      bottom: BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                  child: Text(
                    c['description'].toString(),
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
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            elevation: 0,
          ),
          child: const Text('Close', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _buildRow({required String label, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _buildAttendanceBadge(String status) {
    Color bg;
    Color text;
    Color border;
    String label;
    IconData icon;

    switch (status.toUpperCase()) {
      case 'ATTENDED':
      case 'PRESENT':
        bg = const Color(0xFFECFDF5);
        text = const Color(0xFF059669);
        border = const Color(0xFFA7F3D0);
        label = 'Present';
        icon = Icons.check_circle_outline_rounded;
        break;
      case 'ABSENT':
      case 'STUDENT_NO_SHOW':
      case 'LECTURER_NO_SHOW':
      case 'NO_SHOW':
        bg = const Color(0xFFFEF2F2);
        text = const Color(0xFFDC2626);
        border = const Color(0xFFFECACA);
        label = status.toUpperCase() == 'LECTURER_NO_SHOW' ? 'Lecturer No-Show' : 'No-Show';
        icon = Icons.cancel_outlined;
        break;
      case 'CANCELLED':
        bg = const Color(0xFFFFFBEB);
        text = const Color(0xFFD97706);
        border = const Color(0xFFFDE68A);
        label = 'Cancelled';
        icon = Icons.block_rounded;
        break;
      default:
        bg = const Color(0xFFF1F5F9);
        text = const Color(0xFF64748B);
        border = const Color(0xFFCBD5E1);
        label = 'Not Recorded Yet';
        icon = Icons.schedule_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: text),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: text)),
        ],
      ),
    );
  }
}
