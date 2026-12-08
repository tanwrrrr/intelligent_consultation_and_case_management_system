import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/utils/file_download_helper.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/profile_provider.dart';
import 'admin_toast.dart';

/// Modal dialog matching Image 1 ("Import Users from CSV / Excel")
class AdminImportModal extends StatefulWidget {
  final BuildContext? hostContext;
  final VoidCallback? onImportSuccess;

  const AdminImportModal({super.key, this.hostContext, this.onImportSuccess});

  static Future<void> show(BuildContext context, {VoidCallback? onImportSuccess}) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AdminImportModal(
        hostContext: context,
        onImportSuccess: onImportSuccess,
      ),
    );
  }

  @override
  State<AdminImportModal> createState() => _AdminImportModalState();
}

class _AdminImportModalState extends State<AdminImportModal> {
  String _targetRole = 'STUDENT'; // 'STUDENT' or 'LECTURER'
  String? _selectedFileName;
  List<int>? _selectedFileBytes;
  bool _isDownloadingTemplate = false;
  bool _isImporting = false;

  void _triggerDownload(List<int> bytes, String filename) {
    triggerFileDownload(
      bytes,
      filename,
      mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }

  Future<void> _downloadTemplate() async {
    setState(() => _isDownloadingTemplate = true);
    try {
      final authProv = Provider.of<AuthProvider>(context, listen: false);
      final filename = _targetRole == 'LECTURER'
          ? 'TAR_UMT_Lecturer_Directory_Template.xlsx'
          : 'TAR_UMT_Student_Directory_Template.xlsx';

      final bytes = await authProv.apiClient.getBytes(
        ApiConstants.adminDirectoryTemplateExcel,
        queryParams: {'role': _targetRole},
      );

      _triggerDownload(bytes, filename);
      if (mounted) {
        AdminToast.showSuccess(context, 'Template downloaded: $filename');
      }
    } catch (e) {
      if (mounted) {
        AdminToast.showError(
          context,
          'Unable to download template. Please verify network connection.',
          title: 'Download Failed',
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloadingTemplate = false);
    }
  }

  Future<void> _pickFile() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'csv'],
      );
      if (files.isNotEmpty) {
        final file = files.first;
        List<int>? pickedBytes;
        try {
          final raw = await file.readAsBytes();
          if (raw.isNotEmpty) pickedBytes = raw;
        } catch (_) {}
        if (pickedBytes != null && pickedBytes.isNotEmpty) {
          setState(() {
            _selectedFileName = file.name;
            _selectedFileBytes = pickedBytes;
          });
        } else if (mounted) {
          AdminToast.showError(context, 'Could not read file. Please try selecting it again.');
        }
      }
    } catch (e) {
      if (mounted) {
        AdminToast.showError(context, 'File selection error: $e');
      }
    }
  }

  Future<void> _startImport() async {
    if (_selectedFileBytes == null) {
      AdminToast.showWarning(context, 'Please choose an Excel or CSV file to upload.');
      return;
    }

    setState(() => _isImporting = true);
    final profileProv = Provider.of<ProfileProvider>(context, listen: false);

    try {
      final res = await profileProv.importDirectoryCsv(
        fileBytes: _selectedFileBytes!,
        filename: _selectedFileName ?? 'import.xlsx',
        role: _targetRole,
      );

      if (!mounted) return;

      // Check result counts and errors safely
      final int imported = (res['imported_count'] as num?)?.toInt() ??
          (res['successful_rows'] as num?)?.toInt() ??
          0;
      final int skipped = (res['skipped_count'] as num?)?.toInt() ??
          (res['failed_rows'] as num?)?.toInt() ??
          0;
      final List errors =
          (res['row_level_errors'] as List?) ?? (res['skipped_records'] as List?) ?? const [];
      final errorMsg = res['error'];

      final hostCtx = widget.hostContext;
      Navigator.of(context).pop();

      widget.onImportSuccess?.call();

      if (hostCtx == null || !hostCtx.mounted) return;

      if (errorMsg != null && errorMsg.toString().isNotEmpty) {
        AdminToast.showError(hostCtx, errorMsg.toString(), title: 'Import Failed');
      } else if (skipped > 0) {
        _showResultSummary(hostCtx, imported, skipped, errors);
      } else if (imported > 0) {
        AdminToast.showSuccess(hostCtx, '$imported user account(s) pre-registered successfully.');
      } else {
        AdminToast.showWarning(hostCtx, 'No valid records were imported from the selected file.');
      }
    } catch (e) {
      if (mounted) {
        AdminToast.showError(context, 'Import failed: $e');
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  void _showResultSummary(BuildContext targetCtx, int imported, int skipped, List errors) {
    showDialog(
      context: targetCtx,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              skipped > 0 && imported > 0 ? Icons.info_outline_rounded : Icons.warning_amber_rounded,
              color: const Color(0xFFD97706),
              size: 24,
            ),
            const SizedBox(width: 10),
            const Text('Import Result Summary', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Successfully imported: $imported record(s)\nSkipped / Failed: $skipped record(s)',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, height: 1.5),
              ),
              const SizedBox(height: 12),
              const Text('Row-level issues:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B))),
              const SizedBox(height: 6),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: errors.length,
                  separatorBuilder: (context, index) => const Divider(height: 1),
                  itemBuilder: (_, idx) {
                    final err = errors[idx];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(4)),
                            child: Text('Row ${err['row'] ?? idx + 2}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${err['email'] != null ? '${err['email']} — ' : ''}${err['reason'] ?? 'Validation error'}',
                              style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626)),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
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
                  padding: const EdgeInsets.fromLTRB(22, 20, 16, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: const Icon(Icons.description_rounded, color: Color(0xFF059669), size: 20),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Import Users from CSV / Excel',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Bulk pre-register students or lecturers into the institutional directory.',
                              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                            ),
                          ],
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

                // Body Content
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Role Pill Selector Tabs (Students vs Lecturers)
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildRoleTab(
                                role: 'STUDENT',
                                label: 'Students (@student.tarc.edu.my)',
                                icon: Icons.school_rounded,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: _buildRoleTab(
                                role: 'LECTURER',
                                label: 'Lecturers (@tarc.edu.my)',
                                icon: Icons.person_rounded,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Step 1: Download Template
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: Color(0xFF2563EB),
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: Text(
                                '1',
                                style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Download the template',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                                ),
                                SizedBox(height: 1),
                                Text(
                                  'Get the user import template (CSV/Excel) and fill in the required details.',
                                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            onPressed: _isDownloadingTemplate ? null : _downloadTemplate,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF2563EB),
                              side: const BorderSide(color: Color(0xFF93C5FD)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            ),
                            icon: _isDownloadingTemplate
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.download_rounded, size: 16),
                            label: const Text('Download Template', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Step 2: Upload Completed File
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: Color(0xFF2563EB),
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: Text(
                                '2',
                                style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Import the completed file',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                                ),
                                SizedBox(height: 1),
                                Text(
                                  'Upload the same file after adding the user data.',
                                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Elegant Drag & Drop Container
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: _pickFile,
                          child: Container(
                            height: 110,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _selectedFileName != null ? const Color(0xFF10B981) : const Color(0xFFBFDBFE),
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: _selectedFileName != null
                                  ? Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 28),
                                        const SizedBox(width: 12),
                                        Flexible(
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                _selectedFileName!,
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                '${((_selectedFileBytes?.length ?? 0) / 1024).toStringAsFixed(1)} KB — Click to change file',
                                                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    )
                                  : const Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.cloud_upload_outlined, color: Color(0xFF2563EB), size: 32),
                                        SizedBox(height: 8),
                                        Text(
                                          'Drag and drop your CSV or Excel file here',
                                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                                        ),
                                        SizedBox(height: 2),
                                        Text.rich(
                                          TextSpan(
                                            text: 'or click to ',
                                            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                            children: [
                                              TextSpan(
                                                text: 'browse your file',
                                                style: TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1, color: Color(0xFFE2E8F0)),

                // Footer Actions
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF475569),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: _isImporting ? null : _startImport,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: _isImporting
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.upload_rounded, size: 18),
                        label: const Text('Import Completed File', style: TextStyle(fontWeight: FontWeight.bold)),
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

  Widget _buildRoleTab({required String role, required String label, required IconData icon}) {
    final isSelected = _targetRole == role;
    return GestureDetector(
      onTap: () => setState(() => _targetRole = role),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 1))]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF64748B)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF64748B),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

