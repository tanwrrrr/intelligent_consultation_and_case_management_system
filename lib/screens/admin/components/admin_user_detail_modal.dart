import 'package:flutter/material.dart';
import '../../../core/constants/academic_directory.dart';
import 'admin_status_badge.dart';

/// User Detail Modal matching Image 1
class AdminUserDetailModal extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback? onEditPressed;

  const AdminUserDetailModal({
    super.key,
    required this.user,
    this.onEditPressed,
  });

  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> user,
    VoidCallback? onEditPressed,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AdminUserDetailModal(
        user: user,
        onEditPressed: onEditPressed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fullName = (user['full_name'] ?? 'User').toString();
    final email = (user['email'] ?? '—').toString();
    final role = (user['role_name'] ?? 'STUDENT').toString();
    final status = (user['status'] ?? 'ACTIVE').toString();
    final phone = (user['phone_number'] ?? user['phone'] ?? '').toString();
    final registeredDate = user['created_at'] != null
        ? user['created_at'].toString().substring(0, 10)
        : '—';
    final initial = fullName.isNotEmpty ? fullName[0].toUpperCase() : 'U';

    // Role-specific ID
    final studentId = (user['student_id'] ?? user['student_id_number'])?.toString();
    final staffId = (user['staff_id'] ?? user['staff_id_number'])?.toString();
    final String? instIdLabel = role == 'STUDENT'
        ? (studentId?.isNotEmpty == true ? studentId : null)
        : role == 'LECTURER'
            ? (staffId?.isNotEmpty == true ? staffId : null)
            : null;
    final String idRowLabel = role == 'STUDENT' ? 'Student ID' : (role == 'LECTURER' ? 'Staff ID' : 'User ID');
    final String idRowValue = instIdLabel ?? '#${user['id']}';

    final department = (user['department'] ?? '').toString().trim();
    final campus = (user['campus'] ?? '').toString().trim();
    final faculty = (user['faculty'] ?? '').toString().trim();
    final program = (user['program'] ?? '').toString().trim();
    final displayFaculty = AcademicDirectory.getFacultyCode(faculty);
    final displayProgram = AcademicDirectory.getProgrammeCode(program);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header (matching Image 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: const Icon(Icons.person_outline_rounded, color: Color(0xFF2563EB), size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'User Detail',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, size: 20, color: Color(0xFF94A3B8)),
                        tooltip: 'Close',
                        splashRadius: 18,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),

                // User Profile Header (Avatar + Name + Email)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: const Color(0xFFDBEAFE),
                            child: Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1D4ED8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  fullName,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  email,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF64748B),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Key-Value Rows (matching Image 1)
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          children: [
                            _buildInfoRow('User ID', '#${user['id']}'),
                            if (instIdLabel != null) ...[
                              const Divider(height: 1, color: Color(0xFFE2E8F0)),
                              _buildInfoRow(idRowLabel, instIdLabel),
                            ],
                            const Divider(height: 1, color: Color(0xFFE2E8F0)),
                            _buildInfoRowWidget('Role', AdminStatusBadge(status: role)),
                            const Divider(height: 1, color: Color(0xFFE2E8F0)),
                            _buildInfoRowWidget('Account Status', AdminStatusBadge(status: status)),
                            if (department.isNotEmpty) ...[
                              const Divider(height: 1, color: Color(0xFFE2E8F0)),
                              _buildInfoRow('Department', department),
                            ],
                            if (displayFaculty.isNotEmpty) ...[
                              const Divider(height: 1, color: Color(0xFFE2E8F0)),
                              _buildInfoRow('Faculty', displayFaculty),
                            ],
                            if (displayProgram.isNotEmpty) ...[
                              const Divider(height: 1, color: Color(0xFFE2E8F0)),
                              _buildInfoRow('Programme', displayProgram),
                            ],
                            if (campus.isNotEmpty) ...[
                              const Divider(height: 1, color: Color(0xFFE2E8F0)),
                              _buildInfoRow('Campus', campus),
                            ],
                            const Divider(height: 1, color: Color(0xFFE2E8F0)),
                            _buildInfoRow('Phone Number', phone.isNotEmpty ? phone : '—'),
                            const Divider(height: 1, color: Color(0xFFE2E8F0)),
                            _buildInfoRow('Registered Date', registeredDate),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1, color: Color(0xFFE2E8F0)),

                // Footer Actions (matching Image 1)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (onEditPressed != null) ...[
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            onEditPressed?.call();
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF2563EB),
                            side: const BorderSide(color: Color(0xFF93C5FD)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          label: const Text('Edit Account', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        ),
                        const SizedBox(width: 10),
                      ],
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text('Close', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRowWidget(String label, Widget widget) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
            ),
          ),
          widget,
        ],
      ),
    );
  }
}

