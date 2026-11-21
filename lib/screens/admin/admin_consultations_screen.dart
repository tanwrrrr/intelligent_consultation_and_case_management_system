import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/admin_provider.dart';
import '../../core/utils/name_formatter.dart';
import 'components/admin_compact_table.dart';
import 'components/admin_consultation_detail_modal.dart';
import 'components/admin_status_badge.dart';

class AdminConsultationsScreen extends StatefulWidget {
  const AdminConsultationsScreen({super.key});

  @override
  State<AdminConsultationsScreen> createState() => _AdminConsultationsScreenState();
}

class _AdminConsultationsScreenState extends State<AdminConsultationsScreen> {
  String _selectedStatus = 'ALL';
  String _selectedMode = 'ALL';
  String _sortColumn = 'Date & Time';
  bool _sortAscending = false;
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final adminProv = Provider.of<AdminProvider>(context, listen: false);
      // Guard: skip if already loading or data is already present (e.g. SSE pre-loaded it)
      if (!adminProv.isLoadingConsultations && adminProv.consultations.isEmpty) {
        _loadConsultations();
      }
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

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), _loadConsultations);
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedStatus = 'ALL';
      _selectedMode = 'ALL';
    });
    _loadConsultations();
  }

  bool get _isFiltered =>
      _searchController.text.trim().isNotEmpty ||
      _selectedStatus != 'ALL' ||
      _selectedMode != 'ALL';

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _showConsultationDetails(Map<String, dynamic> c) {
    AdminConsultationDetailModal.show(context, c);
  }

  @override
  Widget build(BuildContext context) {
    final adminProv = Provider.of<AdminProvider>(context);
    final consultations = adminProv.consultations;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: AdminCompactTable<Map<String, dynamic>>(
        title: 'Consultation Management',
        subtitle: 'Cross-faculty consultation bookings, schedules, attendance, and status records',
        icon: Icons.event_note_rounded,
        isLoading: adminProv.isLoadingConsultations,
        errorMessage: adminProv.consultationsError,
        onRefresh: _loadConsultations,
        searchController: _searchController,
        searchHint: 'Search student, lecturer, topic...',
        onSearchChanged: _onSearchChanged,
        emptyTitle: _isFiltered ? 'No records found' : 'No consultations scheduled',
        emptySubtitle: _isFiltered
            ? 'No consultation appointments match your search or filters.'
            : 'Consultation appointments booked by students will appear here.',
        emptyIcon: Icons.event_busy_rounded,
        emptyAction: _isFiltered
            ? OutlinedButton.icon(
                onPressed: _clearFilters,
                icon: const Icon(Icons.clear_all_rounded, size: 16),
                label: const Text('Clear Filters'),
              )
            : null,
        filterDropdowns: [
          AdminTableDropdownFilter(
            label: 'Status',
            icon: Icons.fiber_manual_record_rounded,
            value: _selectedStatus,
            items: const [
              DropdownMenuItem(value: 'ALL', child: Text('Status: All')),
              DropdownMenuItem(value: 'PENDING', child: Text('Status: Pending')),
              DropdownMenuItem(value: 'APPROVED', child: Text('Status: Approved')),
              DropdownMenuItem(value: 'COMPLETED', child: Text('Status: Completed')),
              DropdownMenuItem(value: 'REJECTED', child: Text('Status: Rejected')),
              DropdownMenuItem(value: 'CANCELLED', child: Text('Status: Cancelled')),
            ],
            onChanged: (val) {
              setState(() => _selectedStatus = val ?? 'ALL');
              _loadConsultations();
            },
          ),
          const SizedBox(width: 8),
          AdminTableDropdownFilter(
            label: 'Mode',
            icon: Icons.videocam_outlined,
            value: _selectedMode,
            items: const [
              DropdownMenuItem(value: 'ALL', child: Text('Mode: All')),
              DropdownMenuItem(value: 'PHYSICAL', child: Text('Mode: Physical')),
              DropdownMenuItem(value: 'ONLINE', child: Text('Mode: Online')),
            ],
            onChanged: (val) {
              setState(() => _selectedMode = val ?? 'ALL');
              _loadConsultations();
            },
          ),
        ],
        columns: const [
          AdminTableColumn(title: 'ID', fixedWidth: 55, showSort: true),
          AdminTableColumn(title: 'Topic / Title', flex: 4, showSort: true),
          AdminTableColumn(title: 'Student', flex: 3, showSort: true),
          AdminTableColumn(title: 'Lecturer', flex: 3, showSort: true),
          AdminTableColumn(title: 'Date & Time', fixedWidth: 155, showSort: true),
          AdminTableColumn(title: 'Mode', fixedWidth: 95, showSort: true),
          AdminTableColumn(title: 'Status', fixedWidth: 125, showSort: true),
          AdminTableColumn(title: 'Attendance', fixedWidth: 120),
          AdminTableColumn(title: 'Action', fixedWidth: 55, alignment: Alignment.centerRight, showSort: false),
        ],
        sortColumnTitle: _sortColumn,
        sortAscending: _sortAscending,
        onSort: (col, asc) {
          setState(() {
            _sortColumn = col;
            _sortAscending = asc;
          });
        },
        items: () {
          final sorted = List<Map<String, dynamic>>.from(consultations);
          sorted.sort((a, b) {
            int cmp = 0;
            switch (_sortColumn.toUpperCase()) {
              case 'ID':
                final idA = (a['id'] is int) ? a['id'] as int : int.tryParse(a['id']?.toString() ?? '0') ?? 0;
                final idB = (b['id'] is int) ? b['id'] as int : int.tryParse(b['id']?.toString() ?? '0') ?? 0;
                cmp = idA.compareTo(idB);
                break;
              case 'TOPIC / TITLE':
                cmp = (a['title'] ?? '').toString().toLowerCase().compareTo((b['title'] ?? '').toString().toLowerCase());
                break;
              case 'STUDENT':
                cmp = (a['student_name'] ?? '').toString().toLowerCase().compareTo((b['student_name'] ?? '').toString().toLowerCase());
                break;
              case 'LECTURER':
                cmp = (a['lecturer_name'] ?? '').toString().toLowerCase().compareTo((b['lecturer_name'] ?? '').toString().toLowerCase());
                break;
              case 'MODE':
                cmp = (a['mode'] ?? '').toString().toLowerCase().compareTo((b['mode'] ?? '').toString().toLowerCase());
                break;
              case 'STATUS':
                cmp = (a['status'] ?? '').toString().toLowerCase().compareTo((b['status'] ?? '').toString().toLowerCase());
                break;
              case 'DATE & TIME':
              default:
                final dtStrA = '${a['consultation_date'] ?? ''} ${a['start_time'] ?? ''}'.trim();
                final dtStrB = '${b['consultation_date'] ?? ''} ${b['start_time'] ?? ''}'.trim();
                final dtA = DateTime.tryParse(dtStrA) ?? DateTime(1970);
                final dtB = DateTime.tryParse(dtStrB) ?? DateTime(1970);
                cmp = dtA.compareTo(dtB);
                break;
            }
            return _sortAscending ? cmp : -cmp;
          });
          return sorted;
        }(),
        rowBuilder: (c, index) {
          final mode = c['mode'] ?? 'PHYSICAL';
          final att = c['attendance_status'] ?? '—';
          final formattedLecturer = NameFormatter.formatLecturerName(title: c['lecturer_title'], fullName: c['lecturer_name']);

          return [
            Text('#${c['id']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A))),
            Text(
              c['title'] ?? c['category_name'] ?? 'General Consultation',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0F172A)),
              overflow: TextOverflow.ellipsis,
            ),
            Text(c['student_name'] ?? 'Student', style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)), overflow: TextOverflow.ellipsis),
            Text(formattedLecturer, style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)), overflow: TextOverflow.ellipsis),
            Text('${c['consultation_date'] ?? ''} ${c['start_time'] ?? ''}', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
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
            Tooltip(
              message: 'View Booking Details',
              child: InkWell(
                onTap: () => _showConsultationDetails(c),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Center(
                    child: Icon(Icons.visibility_outlined, size: 15, color: Color(0xFF475569)),
                  ),
                ),
              ),
            ),
          ];
        },
      ),
    );
  }
}
