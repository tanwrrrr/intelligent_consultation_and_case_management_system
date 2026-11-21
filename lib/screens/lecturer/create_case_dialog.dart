import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/case_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_dropdown.dart';

String _formatProgramme(String? prog) {
  if (prog == null || prog.trim().isEmpty) return '';
  final p = prog.trim();
  if (p.length <= 5 && !p.contains(' ')) return p;
  final lower = p.toLowerCase();
  if (lower.contains('software engineering')) return 'RSW';
  if (lower.contains('data science')) return 'RDS';
  if (lower.contains('interactive software') || lower.contains('computer science')) return 'RCS';
  if (lower.contains('information systems') || lower.contains('enterprise information')) return 'RIS';
  if (lower.contains('information technology') || lower.contains('internet tech')) return 'RIT';
  if (lower.contains('accounting')) return 'RAC';
  if (lower.contains('finance') || lower.contains('investment')) return 'RFI';
  if (lower.contains('international business')) return 'RIB';
  if (lower.contains('mechanical')) return 'RME';
  if (lower.contains('electrical') || lower.contains('electronic')) return 'REE';
  if (lower.contains('food science')) return 'RFS';
  if (lower.contains('applied physics') || lower.contains('physics')) return 'RAP';
  if (lower.contains('architecture')) return 'RAR';
  if (lower.contains('quantity surveying')) return 'RQS';
  if (lower.contains('creative multimedia') || lower.contains('multimedia')) return 'RMM';
  if (lower.contains('public relations')) return 'RPR';
  if (lower.contains('psychology')) return 'RPY';
  if (lower.contains('hospitality')) return 'RHM';
  if (lower.contains('foundation in science') || lower.contains('foundation')) return 'FIS';
  return p;
}

class CreateCaseDialog extends StatefulWidget {
  final int? preselectedStudentId;
  final int? preselectedConsultationId;
  final String? preselectedTitle;

  const CreateCaseDialog({
    super.key,
    this.preselectedStudentId,
    this.preselectedConsultationId,
    this.preselectedTitle,
  });

  @override
  State<CreateCaseDialog> createState() => _CreateCaseDialogState();
}

class _CreateCaseDialogState extends State<CreateCaseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  int? _selectedStudentProfileId;
  int? _selectedCategoryId;
  String _priority = 'MEDIUM'; // LOW, MEDIUM, HIGH, CRITICAL
  bool _hasSubmitted = false;

  @override
  void initState() {
    super.initState();
    if (widget.preselectedTitle != null) {
      _titleController.text = widget.preselectedTitle!;
    }
    _selectedStudentProfileId = widget.preselectedStudentId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final caseProvider = Provider.of<CaseProvider>(context, listen: false);
      final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
      caseProvider.fetchConsultableStudents();
      profileProvider.fetchCategories();

      // No default category – user must select one explicitly
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _hasSubmitted = true);
    if (!_formKey.currentState!.validate()) return;
    if (_selectedStudentProfileId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a student for this case.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final caseProvider = Provider.of<CaseProvider>(context, listen: false);
    final ok = await caseProvider.createCase({
      'title': _titleController.text.trim(),
      'description': _descriptionController.text.trim(),
      'student_profile_id': _selectedStudentProfileId,
      'category_id': _selectedCategoryId,
      'initial_consultation_id': widget.preselectedConsultationId,
      'priority': _priority,
    });

    if (mounted) {
      if (ok) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Consultation case opened successfully!'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(caseProvider.errorMessage ?? 'Failed to open case.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final caseProvider = Provider.of<CaseProvider>(context);
    final profileProvider = Provider.of<ProfileProvider>(context);
    final students = caseProvider.consultableStudents;
    final categories = profileProvider.categories;

    final screenHeight = MediaQuery.of(context).size.height;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 500,
          maxHeight: screenHeight * 0.88,
        ),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Form(
            key: _formKey,
            autovalidateMode: _hasSubmitted ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.roleLecturer.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.folder_shared, color: AppColors.roleLecturer),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Open Consultation Case',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Color(0xFF64748B)),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Divider(height: 20),

                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Student Picker
                        const Text('1. Select Student', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 6),
                        AppDropdownFormField<int>(
                          initialValue: _selectedStudentProfileId,
                          hintText: caseProvider.isLoading
                              ? 'Loading students...'
                              : (students.isEmpty ? 'No active students found' : 'Choose student to track...'),
                          items: students.map((s) {
                            final idStr = (s.studentIdNumber != null && s.studentIdNumber!.isNotEmpty)
                                ? ' (${s.studentIdNumber})'
                                : '';
                            final cleanProg = _formatProgramme(s.program);
                            final progStr = cleanProg.isNotEmpty
                                ? ' • $cleanProg'
                                : '';
                            return AppDropdownItem<int>(
                              value: s.studentProfileId,
                              label: '${s.studentName}$idStr$progStr',
                            );
                          }).toList(),
                          onSelectionChanged: (val) {
                            setState(() => _selectedStudentProfileId = val);
                            if (_hasSubmitted) _formKey.currentState?.validate();
                          },
                          validator: (val) => val == null ? 'Please select a student' : null,
                        ),
                        const SizedBox(height: 14),

                        // Category Picker
                        if (categories.isNotEmpty) ...[
                          const Text('2. Consultation Category', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 6),
                          AppDropdownFormField<int>(
                            initialValue: _selectedCategoryId,
                            hintText: 'Select category...',
                            items: categories.map((c) {
                              return AppDropdownItem<int>(
                                value: c.id,
                                label: c.name,
                              );
                            }).toList(),
                            onSelectionChanged: (val) {
                              setState(() => _selectedCategoryId = val);
                              if (_hasSubmitted) _formKey.currentState?.validate();
                            },
                            validator: (val) => val == null ? 'Please select a consultation category' : null,
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Priority
                        const Text('3. Case Priority Level', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 6),
                        AppDropdown<String>(
                          value: _priority,
                          items: const [
                            AppDropdownItem(value: 'LOW', label: '🟢 Low Priority'),
                            AppDropdownItem(value: 'MEDIUM', label: '🔵 Medium Priority (Standard)'),
                            AppDropdownItem(value: 'HIGH', label: '🟠 High Priority'),
                            AppDropdownItem(value: 'CRITICAL', label: '🔴 Critical (Urgent Focus)'),
                          ],
                          onChanged: (val) => setState(() => _priority = val),
                        ),
                        const SizedBox(height: 14),

                        // Case Title
                        TextFormField(
                          controller: _titleController,
                          decoration: const InputDecoration(
                            labelText: 'Case Title / Topic',
                            hintText: 'e.g. FYP Literature Review & Algorithm Guidance',
                          ),
                          onChanged: (_) {
                            if (_hasSubmitted) _formKey.currentState?.validate();
                          },
                          validator: (val) => val == null || val.trim().isEmpty ? 'Title is required' : null,
                        ),
                        const SizedBox(height: 12),

                        // Case Description / Plan
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Initial Case Goals & Scope',
                            hintText: 'Outline the continuous follow-up expectations and academic milestones for this student...',
                          ),
                          onChanged: (_) {
                            if (_hasSubmitted) _formKey.currentState?.validate();
                          },
                          validator: (val) => val == null || val.trim().isEmpty ? 'Description is required' : null,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Submit Button
                ElevatedButton.icon(
                  onPressed: caseProvider.isLoading ? null : _submit,
                  icon: const Icon(Icons.check),
                  label: caseProvider.isLoading
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Open Consultation Case'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
