import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/case_provider.dart';
import '../../providers/profile_provider.dart';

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

      if (profileProvider.categories.isNotEmpty) {
        setState(() {
          _selectedCategoryId = profileProvider.categories.first.id;
        });
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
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

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.all(24),
        constraints: const BoxConstraints(maxWidth: 540),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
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
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Divider(height: 24),

                // Student Picker
                const Text('1. Select Student', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<int>(
                  initialValue: _selectedStudentProfileId,
                  isExpanded: true,
                  decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                  hint: const Text('Choose student to track...'),
                  items: students.map((s) {
                    return DropdownMenuItem<int>(
                      value: s.studentProfileId,
                      child: Text('${s.studentName} (${s.studentIdNumber})', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) => setState(() => _selectedStudentProfileId = val),
                  validator: (val) => val == null ? 'Please select a student' : null,
                ),
                const SizedBox(height: 14),

                // Category Picker
                const Text('2. Consultation Category', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<int>(
                  initialValue: _selectedCategoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                  items: categories.map((c) {
                    return DropdownMenuItem<int>(
                      value: c.id,
                      child: Text(c.name, overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) => setState(() => _selectedCategoryId = val),
                ),
                const SizedBox(height: 14),

                // Priority
                const Text('3. Case Priority Level', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: _priority,
                  decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                  items: const [
                    DropdownMenuItem(value: 'LOW', child: Text('Low Priority')),
                    DropdownMenuItem(value: 'MEDIUM', child: Text('Medium Priority (Standard)')),
                    DropdownMenuItem(value: 'HIGH', child: Text('High Priority')),
                    DropdownMenuItem(value: 'CRITICAL', child: Text('Critical (Urgent Focus)')),
                  ],
                  onChanged: (val) => setState(() => _priority = val ?? 'MEDIUM'),
                ),
                const SizedBox(height: 14),

                // Case Title
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Case Title / Topic',
                    hintText: 'e.g. FYP Literature Review & Algorithm Guidance',
                  ),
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
                  validator: (val) => val == null || val.trim().isEmpty ? 'Description is required' : null,
                ),
                const SizedBox(height: 24),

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
