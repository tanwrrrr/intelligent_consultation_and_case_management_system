import 'package:flutter/material.dart';
import '../../../core/utils/name_formatter.dart';
import 'admin_status_badge.dart';

class AdminCaseDetailModal extends StatelessWidget {
  final Map<String, dynamic> caseData;

  const AdminCaseDetailModal({
    super.key,
    required this.caseData,
  });

  static Future<void> show(BuildContext context, Map<String, dynamic> caseData) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AdminCaseDetailModal(caseData: caseData),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = caseData;
    final status = (c['status'] ?? 'OPEN').toString().toUpperCase();
    final progress = (status == 'RESOLVED' || status == 'CLOSED')
        ? 100
        : (c['progress_percentage'] is int
            ? c['progress_percentage'] as int
            : int.tryParse(c['progress_percentage']?.toString() ?? '0') ?? 0);
    final followupCount = c['followup_count'] ?? 0;
    final createdDate = c['created_at'] != null
        ? c['created_at'].toString().substring(0, 10)
        : '—';
    final studentId = c['student_id_number'] ?? c['student_id'] ?? 'N/A';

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
                colors: [Color(0xFFF5F3FF), Color(0xFFEDE9FE)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFDDD6FE)),
            ),
            child: const Icon(Icons.folder_shared_rounded, color: Color(0xFF7C3AED), size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      c['case_number'] ?? 'CASE',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(width: 10),
                    AdminStatusBadge(status: status),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  c['title'] ?? 'Consultation Case',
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

              // ── Section 1: Participants ──────────────────────────────────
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
                    // Student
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

                    // Program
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
                              c['program'] ?? '—',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                            ),
                          ),
                          if ((c['faculty'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Text('• ${c['faculty']}', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                          ],
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),

                    // Assigned Lecturer
                    _buildRow(
                      label: 'Assigned Lecturer',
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

                    // Department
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

              // ── Section 2: Case Progress & Tracking ─────────────────────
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
                    if (c['initial_consultation_id'] != null) ...[
                      _buildRow(
                        label: 'Origin Consultation',
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: Text(
                            'Consultation #${c['initial_consultation_id']}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1D4ED8)),
                          ),
                        ),
                      ),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    ],

                    _buildRow(
                      label: 'Case Status',
                      child: AdminStatusBadge(status: status),
                    ),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),

                    _buildRow(
                      label: 'Progress',
                      child: Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (progress / 100.0).clamp(0.0, 1.0),
                                minHeight: 7,
                                backgroundColor: const Color(0xFFE2E8F0),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  progress >= 100 ? const Color(0xFF10B981) : const Color(0xFF7C3AED),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '$progress% completed',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: progress >= 100 ? const Color(0xFF059669) : const Color(0xFF7C3AED),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),

                    _buildRow(
                      label: 'Follow-up Sessions',
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F3FF),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFDDD6FE)),
                        ),
                        child: Text(
                          '$followupCount logged',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF6D28D9)),
                        ),
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),

                    _buildRow(
                      label: 'Created Date',
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Icon(Icons.calendar_month_rounded, size: 13, color: Color(0xFF059669)),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            createdDate,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ── Case description ─────────────────────────────────────────
              if (c['description'] != null && c['description'].toString().trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Case Problem Scope & Objectives:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(8),
                      bottomRight: Radius.circular(8),
                      topLeft: Radius.circular(2),
                      bottomLeft: Radius.circular(2),
                    ),
                    border: Border(
                      left: BorderSide(color: Color(0xFF7C3AED), width: 3.5),
                      top: BorderSide(color: Color(0xFFE2E8F0)),
                      right: BorderSide(color: Color(0xFFE2E8F0)),
                      bottom: BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                  child: Text(
                    c['description'],
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.45),
                  ),
                ),
              ],

              // ── Resolution summary ───────────────────────────────────────
              if (c['resolution_summary'] != null && c['resolution_summary'].toString().trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Resolution Summary:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF047857)),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Text(
                    c['resolution_summary'],
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF065F46), height: 1.4),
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
            backgroundColor: const Color(0xFF7C3AED),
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
            width: 128,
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
}
