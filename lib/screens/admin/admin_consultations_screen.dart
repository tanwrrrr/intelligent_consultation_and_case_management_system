import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/admin_provider.dart';
import 'components/admin_data_table.dart';
import 'components/admin_status_badge.dart';

class AdminConsultationsScreen extends StatefulWidget {
  const AdminConsultationsScreen({super.key});

  @override
  State<AdminConsultationsScreen> createState() => _AdminConsultationsScreenState();
}

class _AdminConsultationsScreenState extends State<AdminConsultationsScreen> {
  String _selectedStatus = 'ALL';
  String _selectedMode = 'ALL';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadConsultations();
    });
  }

  void _loadConsultations() {
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    adminProv.fetchConsultations(
      status: _selectedStatus == 'ALL' ? null : _selectedStatus,
      mode: _selectedMode == 'ALL' ? null : _selectedMode,
      search: _searchController.text.trim(),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showConsultationDetails(Map<String, dynamic> c) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.event_note_rounded, color: Color(0xFF2563EB)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Consultation #${c['id']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  Text(c['title'] ?? 'General Consultation', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                ],
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Student', '${c['student_name']} (${c['student_id_number'] ?? 'N/A'})'),
              _buildDetailRow('Program', '${c['program'] ?? 'N/A'} • ${c['faculty'] ?? ''}'),
              const Divider(height: 16),
              _buildDetailRow('Lecturer', '${c['lecturer_name']} (${c['lecturer_title'] ?? 'Dr.'})'),
              _buildDetailRow('Department', c['department'] ?? 'Computer Science'),
              const Divider(height: 16),
              _buildDetailRow('Date & Time', '${c['consultation_date']} at ${c['start_time']} - ${c['end_time']}'),
              _buildDetailRow('Category', c['category_name'] ?? 'General Academic'),
              _buildDetailRow('Mode', '${c['mode']} (${c['meeting_link_or_venue'] ?? 'TBD'})'),
              _buildDetailRow('Booking Status', c['status'] ?? 'PENDING'),
              _buildDetailRow('Attendance', c['attendance_status'] ?? 'Not Recorded Yet'),
              if (c['description'] != null) ...[
                const SizedBox(height: 10),
                const Text('Student Notes / Topic Description:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(c['description'], style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155))),
                ),
              ],
              if (c['rejection_reason'] != null) ...[
                const SizedBox(height: 8),
                Text('Rejection Reason: ${c['rejection_reason']}', style: const TextStyle(fontSize: 12, color: Color(0xFFEF4444))),
              ],
              if (c['cancellation_reason'] != null) ...[
                const SizedBox(height: 8),
                Text('Cancellation Reason: ${c['cancellation_reason']}', style: const TextStyle(fontSize: 12, color: Color(0xFFEF4444))),
              ],
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
            ),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final adminProv = Provider.of<AdminProvider>(context);
    final consultations = adminProv.consultations;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: AdminDataTableCard<Map<String, dynamic>>(
        title: 'Consultation Management & Live Monitoring',
        subtitle: 'Cross-faculty consultation bookings, schedules, attendance, and status records',
        isLoading: adminProv.isLoading,
        errorMessage: adminProv.errorMessage,
        onRefresh: _loadConsultations,
        filterWidgets: [
          // Search Input
          SizedBox(
            width: 240,
            height: 40,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search student, lecturer, topic...',
                hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                prefixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF64748B)),
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              ),
              onSubmitted: (_) => _loadConsultations(),
            ),
          ),

          // Status Filter
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedStatus,
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('All Statuses', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'PENDING', child: Text('Pending', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'APPROVED', child: Text('Approved', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'COMPLETED', child: Text('Completed', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'REJECTED', child: Text('Rejected', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'CANCELLED', child: Text('Cancelled', style: TextStyle(fontSize: 13))),
                ],
                onChanged: (val) {
                  setState(() => _selectedStatus = val ?? 'ALL');
                  _loadConsultations();
                },
              ),
            ),
          ),

          // Mode Filter
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedMode,
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('All Modes', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'PHYSICAL', child: Text('Physical (In-Person)', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'ONLINE', child: Text('Online (Video Call)', style: TextStyle(fontSize: 13))),
                ],
                onChanged: (val) {
                  setState(() => _selectedMode = val ?? 'ALL');
                  _loadConsultations();
                },
              ),
            ),
          ),
        ],
        columnHeaders: const [
          'ID',
          'Topic / Title',
          'Student',
          'Lecturer',
          'Date & Time',
          'Mode',
          'Status',
          'Attendance',
          'Action',
        ],
        items: consultations,
        rowBuilder: (c) {
          final mode = c['mode'] ?? 'PHYSICAL';
          final att = c['attendance_status'] ?? '—';

          return [
            Text('#${c['id']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(
              c['title'] ?? c['category_name'] ?? 'General Consultation',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(c['student_name'] ?? 'Student'),
            Text(c['lecturer_name'] ?? 'Lecturer'),
            Text('${c['consultation_date']} ${c['start_time']}'),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  mode == 'ONLINE' ? Icons.videocam_rounded : Icons.location_on_rounded,
                  size: 14,
                  color: mode == 'ONLINE' ? const Color(0xFF2563EB) : const Color(0xFF059669),
                ),
                const SizedBox(width: 4),
                Text(mode, style: const TextStyle(fontSize: 12)),
              ],
            ),
            AdminStatusBadge(status: c['status'] ?? 'PENDING'),
            AdminStatusBadge(status: att),
            IconButton(
              icon: const Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFF2563EB)),
              tooltip: 'View Booking Details',
              onPressed: () => _showConsultationDetails(c),
            ),
          ];
        },
      ),
    );
  }
}
