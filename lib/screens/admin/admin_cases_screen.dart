import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/admin_provider.dart';
import '../../core/utils/name_formatter.dart';
import 'components/admin_case_detail_modal.dart';
import 'components/admin_compact_table.dart';
import 'components/admin_status_badge.dart';

class AdminCasesScreen extends StatefulWidget {
  const AdminCasesScreen({super.key});

  @override
  State<AdminCasesScreen> createState() => _AdminCasesScreenState();
}

class _AdminCasesScreenState extends State<AdminCasesScreen> {
  String _selectedStatus = 'ALL';
  String _sortColumn = 'Created Date';
  bool _sortAscending = false;
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final adminProv = Provider.of<AdminProvider>(context, listen: false);
      if (!adminProv.isLoadingCases && adminProv.cases.isEmpty) {
        _loadCases();
      }
    });
  }

  void _loadCases() {
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    adminProv.fetchCases(
      status: _selectedStatus == 'ALL' ? null : _selectedStatus,
      search: _searchController.text.trim(),
    );
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), _loadCases);
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedStatus = 'ALL';
    });
    _loadCases();
  }

  bool get _isFiltered =>
      _searchController.text.trim().isNotEmpty ||
      _selectedStatus != 'ALL';

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _showCaseDetails(Map<String, dynamic> c) {
    AdminCaseDetailModal.show(context, c);
  }

  @override
  Widget build(BuildContext context) {
    final adminProv = Provider.of<AdminProvider>(context);
    final cases = adminProv.cases;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: AdminCompactTable<Map<String, dynamic>>(
        title: 'Case Monitoring & Oversight',
        subtitle: 'System oversight of ongoing academic problem resolution and multi-session mentorship cases',
        icon: Icons.folder_shared_rounded,
        isLoading: adminProv.isLoadingCases,
        errorMessage: adminProv.casesError,
        onRefresh: _loadCases,
        searchController: _searchController,
        searchHint: 'Search case number, student, topic...',
        onSearchChanged: _onSearchChanged,
        emptyTitle: _isFiltered ? 'No records found' : 'No student cases',
        emptySubtitle: _isFiltered
            ? 'No student cases match your search or filters.'
            : 'Academic support and disciplinary tracking cases will appear here.',
        emptyIcon: Icons.folder_off_rounded,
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
              DropdownMenuItem(value: 'IN_PROGRESS', child: Text('Status: In Progress')),
              DropdownMenuItem(value: 'RESOLVED', child: Text('Status: Resolved')),
              DropdownMenuItem(value: 'CLOSED', child: Text('Status: Closed')),
            ],
            onChanged: (val) {
              setState(() => _selectedStatus = val ?? 'ALL');
              _loadCases();
            },
          ),
        ],
        columns: const [
          AdminTableColumn(title: 'Case No', fixedWidth: 120, showSort: true),
          AdminTableColumn(title: 'Case Title', flex: 5, showSort: true),
          AdminTableColumn(title: 'Student', flex: 3, showSort: true),
          AdminTableColumn(title: 'Lecturer', flex: 3, showSort: true),
          AdminTableColumn(title: 'Progress', fixedWidth: 120, showSort: true),
          AdminTableColumn(title: 'Status', fixedWidth: 110, showSort: true),
          AdminTableColumn(title: 'Created Date', fixedWidth: 110, showSort: true),
          AdminTableColumn(title: 'Action', fixedWidth: 60, alignment: Alignment.centerRight, showSort: false),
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
          final sorted = List<Map<String, dynamic>>.from(cases);
          sorted.sort((a, b) {
            int cmp = 0;
            switch (_sortColumn.toUpperCase()) {
              case 'CASE NO':
                cmp = (a['case_number'] ?? '').toString().compareTo((b['case_number'] ?? '').toString());
                break;
              case 'CASE TITLE':
                cmp = (a['title'] ?? '').toString().toLowerCase().compareTo((b['title'] ?? '').toString().toLowerCase());
                break;
              case 'STUDENT':
                cmp = (a['student_name'] ?? '').toString().toLowerCase().compareTo((b['student_name'] ?? '').toString().toLowerCase());
                break;
              case 'LECTURER':
                cmp = (a['lecturer_name'] ?? '').toString().toLowerCase().compareTo((b['lecturer_name'] ?? '').toString().toLowerCase());
                break;
              case 'PROGRESS':
                final pA = (a['progress_percentage'] is num) ? (a['progress_percentage'] as num).toInt() : int.tryParse(a['progress_percentage']?.toString() ?? '0') ?? 0;
                final pB = (b['progress_percentage'] is num) ? (b['progress_percentage'] as num).toInt() : int.tryParse(b['progress_percentage']?.toString() ?? '0') ?? 0;
                cmp = pA.compareTo(pB);
                break;
              case 'STATUS':
                cmp = (a['status'] ?? '').toString().toLowerCase().compareTo((b['status'] ?? '').toString().toLowerCase());
                break;
              case 'CREATED DATE':
              default:
                final dtA = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1970);
                final dtB = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1970);
                cmp = dtA.compareTo(dtB);
                break;
            }
            return _sortAscending ? cmp : -cmp;
          });
          return sorted;
        }(),
        rowBuilder: (c, index) {
          final status = (c['status'] ?? 'OPEN').toString().toUpperCase();
          final int rawPct = c['progress_percentage'] is num
              ? (c['progress_percentage'] as num).toInt()
              : int.tryParse(c['progress_percentage']?.toString() ?? '0') ?? 0;
          final int pct = (status == 'RESOLVED' || status == 'CLOSED') ? 100 : rawPct;
          final formattedLecturer = NameFormatter.formatLecturerName(title: c['lecturer_title'], fullName: c['lecturer_name']);

          return [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Text(
                c['case_number'] ?? 'CASE',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF2563EB), fontFamily: 'monospace'),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  c['title'] ?? 'Academic Case',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0F172A)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (c['initial_consultation_id'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Origin: Consultation #${c['initial_consultation_id']}',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                    ),
                  ),
              ],
            ),
            Text(c['student_name'] ?? 'Student', style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)), overflow: TextOverflow.ellipsis),
            Text(formattedLecturer, style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)), overflow: TextOverflow.ellipsis),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 55,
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
                Text('$pct%', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
              ],
            ),
            AdminStatusBadge(status: c['status'] ?? 'OPEN'),
            Text(c['created_at']?.toString().substring(0, 10) ?? '—', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            Tooltip(
              message: 'View Case Details',
              child: InkWell(
                onTap: () => _showCaseDetails(c),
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
                    child: Icon(Icons.visibility_outlined, size: 15, color: Color(0xFF7C3AED)),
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
