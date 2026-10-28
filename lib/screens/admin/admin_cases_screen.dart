import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/admin_provider.dart';
import 'components/admin_data_table.dart';
import 'components/admin_status_badge.dart';

class AdminCasesScreen extends StatefulWidget {
  const AdminCasesScreen({super.key});

  @override
  State<AdminCasesScreen> createState() => _AdminCasesScreenState();
}

class _AdminCasesScreenState extends State<AdminCasesScreen> {
  String _selectedStatus = 'ALL';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCases();
    });
  }

  void _loadCases() {
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    adminProv.fetchCases(
      status: _selectedStatus == 'ALL' ? null : _selectedStatus,
      search: _searchController.text.trim(),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showCaseDetails(Map<String, dynamic> c) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F3FF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.folder_shared_rounded, color: Color(0xFF7C3AED)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c['case_number'] ?? 'CASE', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  Text(c['title'] ?? 'Consultation Case', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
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
              _buildDetailRow('Program', '${c['program'] ?? ''} • ${c['faculty'] ?? ''}'),
              const Divider(height: 16),
              _buildDetailRow('Assigned Lecturer', '${c['lecturer_name']} (${c['lecturer_title'] ?? 'Dr.'})'),
              _buildDetailRow('Department', c['department'] ?? 'Computer Science'),
              const Divider(height: 16),
              _buildDetailRow('Case Status', c['status'] ?? 'OPEN'),
              _buildDetailRow('Progress', '${c['progress_percentage'] ?? 0}% completed'),
              _buildDetailRow('Follow-up Sessions', '${c['followup_count'] ?? 0} logged'),
              _buildDetailRow('Created Date', c['created_at']?.toString().substring(0, 10) ?? '—'),
              if (c['description'] != null) ...[
                const SizedBox(height: 10),
                const Text('Case Problem Scope & Objectives:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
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
              if (c['resolution_summary'] != null) ...[
                const SizedBox(height: 10),
                const Text('Resolution Summary:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF047857))),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Text(c['resolution_summary'], style: const TextStyle(fontSize: 12.5, color: Color(0xFF065F46))),
                ),
              ],
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AED),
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
            width: 130,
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
    final cases = adminProv.cases;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: AdminDataTableCard<Map<String, dynamic>>(
        title: 'Case Monitoring & Oversight',
        subtitle: 'System oversight of ongoing academic problem resolution and multi-session mentorship cases',
        isLoading: adminProv.isLoading,
        errorMessage: adminProv.errorMessage,
        onRefresh: _loadCases,
        filterWidgets: [
          // Search Input
          SizedBox(
            width: 240,
            height: 40,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search case number, student, topic...',
                hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                prefixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF64748B)),
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              ),
              onSubmitted: (_) => _loadCases(),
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
                  DropdownMenuItem(value: 'OPEN', child: Text('Open', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'IN_PROGRESS', child: Text('In Progress', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'RESOLVED', child: Text('Resolved', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'CLOSED', child: Text('Closed', style: TextStyle(fontSize: 13))),
                ],
                onChanged: (val) {
                  setState(() => _selectedStatus = val ?? 'ALL');
                  _loadCases();
                },
              ),
            ),
          ),
        ],
        columnHeaders: const [
          'Case No',
          'Case Title',
          'Student',
          'Lecturer',
          'Progress',
          'Status',
          'Created Date',
          'Action',
        ],
        items: cases,
        rowBuilder: (c) {
          final int pct = c['progress_percentage'] is num
              ? (c['progress_percentage'] as num).toInt()
              : int.tryParse(c['progress_percentage']?.toString() ?? '0') ?? 0;

          return [
            Text(c['case_number'] ?? 'CASE', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
            Text(c['title'] ?? 'Academic Case', style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(c['student_name'] ?? 'Student'),
            Text(c['lecturer_name'] ?? 'Lecturer'),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 60,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (pct / 100.0).clamp(0.0, 1.0),
                      backgroundColor: const Color(0xFFE2E8F0),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        pct >= 100 ? const Color(0xFF10B981) : const Color(0xFF7C3AED),
                      ),
                      minHeight: 6,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text('$pct%', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
              ],
            ),
            AdminStatusBadge(status: c['status'] ?? 'OPEN'),
            Text(c['created_at']?.toString().substring(0, 10) ?? '—'),
            IconButton(
              icon: const Icon(Icons.visibility_outlined, size: 18, color: Color(0xFF7C3AED)),
              tooltip: 'View Case Details',
              onPressed: () => _showCaseDetails(c),
            ),
          ];
        },
      ),
    );
  }
}
