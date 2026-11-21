import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/case_provider.dart';
import '../common/case_detail_screen.dart';
import 'create_case_dialog.dart';

class LecturerCasesScreen extends StatefulWidget {
  const LecturerCasesScreen({super.key});

  @override
  State<LecturerCasesScreen> createState() => _LecturerCasesScreenState();
}

class _LecturerCasesScreenState extends State<LecturerCasesScreen> {
  String _selectedFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCases();
    });
  }

  void _loadCases() {
    Provider.of<CaseProvider>(context, listen: false).fetchCases(status: _selectedFilter);
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'OPEN':
        return AppColors.info;
      case 'IN_PROGRESS':
        return AppColors.warning;
      case 'RESOLVED':
        return AppColors.success;
      case 'CLOSED':
        return AppColors.textSecondary;
      default:
        return AppColors.textMuted;
    }
  }

  Color _getPriorityColor(String priority) {
    switch (priority) {
      case 'CRITICAL':
        return AppColors.error;
      case 'HIGH':
        return const Color(0xFFEA580C);
      case 'MEDIUM':
        return AppColors.warning;
      case 'LOW':
        return AppColors.success;
      default:
        return AppColors.textSecondary;
    }
  }

  void _openCreateDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => const CreateCaseDialog(),
    );
    if (result == true && mounted) {
      Provider.of<CaseProvider>(context, listen: false).fetchCases(status: _selectedFilter, silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final caseProvider = Provider.of<CaseProvider>(context);
    final cases = caseProvider.cases;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Case Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadCases,
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Open New Case',
            onPressed: _openCreateDialog,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateDialog,
        icon: const Icon(Icons.add),
        label: const Text('Open Case'),
      ),
      body: Column(
        children: [
          // Filter Chips Row
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['ALL', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'].map((status) {
                  final isSelected = _selectedFilter == status;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(status == 'ALL' ? 'All Cases' : status.replaceAll('_', ' ')),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() => _selectedFilter = status);
                          _loadCases();
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const Divider(height: 1),

          // Cases List
          Expanded(
            child: caseProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : cases.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.folder_open, size: 64, color: AppColors.roleLecturer.withValues(alpha: 0.4)),
                            const SizedBox(height: 16),
                            Text(
                              _selectedFilter == 'ALL'
                                  ? 'No cases on record'
                                  : 'No "$_selectedFilter" cases found',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'You do not have any active or past cases.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton.icon(
                              onPressed: _openCreateDialog,
                              icon: const Icon(Icons.add),
                              label: const Text('Open First Case'),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: cases.length,
                        itemBuilder: (ctx, idx) {
                          final c = cases[idx];
                          final statusColor = _getStatusColor(c.status);
                          final priorityColor = _getPriorityColor(c.priority);

                          return Card(
                            margin: const EdgeInsets.only(bottom: 14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CaseDetailScreen(caseId: c.id, isLecturer: true),
                                  ),
                                ).then((_) {
                                  if (mounted) {
                                    Provider.of<CaseProvider>(context, listen: false).fetchCases(status: _selectedFilter, silent: true);
                                  }
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Top Row: Case Number, Status, Priority
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppColors.primaryLight,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.folder_outlined, size: 12, color: AppColors.primary),
                                              const SizedBox(width: 4),
                                              Text(
                                                c.caseNumber.isNotEmpty ? c.caseNumber : 'Case',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: statusColor.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            c.status.replaceAll('_', ' '),
                                            style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: priorityColor.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            c.priority,
                                            style: TextStyle(color: priorityColor, fontWeight: FontWeight.bold, fontSize: 11),
                                          ),
                                        ),
                                        const Spacer(),
                                        const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textMuted),
                                      ],
                                    ),
                                    const SizedBox(height: 10),

                                    // Title
                                    Text(
                                      c.title,
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 6),

                                    // Student info
                                    Row(
                                      children: [
                                        const Icon(Icons.person, size: 14, color: AppColors.roleStudent),
                                        const SizedBox(width: 4),
                                        Text(
                                          c.studentName ?? 'Student',
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.roleStudent),
                                        ),
                                        if (c.studentIdNumber != null) ...[
                                          const SizedBox(width: 6),
                                          Text('• ${c.studentIdNumber}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 8),

                                    // Description preview
                                    Text(
                                      c.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 12),
                                    const Divider(height: 1),
                                    const SizedBox(height: 10),

                                    // Progress bar & follow-ups count
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  const Text('Progress', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                                  Text(
                                                    '${c.progressPercentage}%',
                                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              ClipRRect(
                                                borderRadius: BorderRadius.circular(4),
                                                child: LinearProgressIndicator(
                                                  value: c.progressPercentage / 100.0,
                                                  minHeight: 6,
                                                  backgroundColor: AppColors.cardBorder,
                                                  valueColor: AlwaysStoppedAnimation<Color>(
                                                    c.progressPercentage >= 80 ? AppColors.success : AppColors.primary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 20),
                                        Row(
                                          children: [
                                            const Icon(Icons.history, size: 14, color: AppColors.textMuted),
                                            const SizedBox(width: 4),
                                            Text(
                                              '${c.followupCount ?? 0} sessions',
                                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
