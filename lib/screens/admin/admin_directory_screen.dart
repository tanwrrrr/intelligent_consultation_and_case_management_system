import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/academic_directory.dart';
import '../../core/constants/api_constants.dart';
import '../../core/utils/file_download_helper.dart';
import '../../core/utils/name_formatter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_dropdown.dart';
import 'components/admin_compact_table.dart';
import 'components/admin_confirm_dialog.dart';
import 'components/admin_import_modal.dart';
import 'components/admin_status_badge.dart';
import 'components/admin_modal_card.dart';
import 'components/admin_toast.dart';

// Universal web/mobile download helper
void _triggerBinaryDownload(List<int> bytes, String filename, {String mimeType = 'application/octet-stream'}) {
  triggerFileDownload(bytes, filename, mimeType: mimeType);
}


class AdminDirectoryScreen extends StatefulWidget {
  const AdminDirectoryScreen({super.key});

  @override
  State<AdminDirectoryScreen> createState() => _AdminDirectoryScreenState();
}

class _AdminDirectoryScreenState extends State<AdminDirectoryScreen> {
  static String formatFacultyAbbr(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '—';
    final s = raw.toUpperCase();
    if (s.contains('FOCS') || s.contains('COMPUTING')) return 'FOCS';
    if (s.contains('FAFB') || s.contains('ACCOUNTANCY') || s.contains('BUSINESS')) return 'FAFB';
    if (s.contains('FOAS') || s.contains('APPLIED SCIENCE')) return 'FOAS';
    if (s.contains('FOBE') || s.contains('BUILT ENVIRONMENT')) return 'FOBE';
    if (s.contains('FEBE') || s.contains('FOET') || s.contains('ENGINEERING')) return 'FOET';
    if (s.contains('FCCI') || s.contains('COMMUNICATION') || s.contains('CREATIVE')) return 'FCCI';
    if (s.contains('FSSH') || s.contains('SOCIAL SCIENCE')) return 'FSSH';
    if (s.contains('CPUS') || s.contains('PRE-UNIVERSITY')) return 'CPUS';
    return raw.trim();
  }

  /// Shorten programme/department full names to compact codes/abbreviations.
  static String formatProgAbbr(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '—';
    final s = raw.toUpperCase().trim();
    // Already a short code (≤4 chars)
    if (s.length <= 4 && RegExp(r'^[A-Z0-9]+$').hasMatch(s)) return s;

    // Check if starts with a 3-4 letter code (e.g. "RSW - Bachelor of Software Engineering")
    final prefixMatch = RegExp(r'^([A-Z0-9]{3,4})\s*-\s*').firstMatch(s);
    if (prefixMatch != null) return prefixMatch.group(1)!;

    // Authoritative lookup across all faculties in AcademicDirectory.programmeCodeMapping
    for (final entry in AcademicDirectory.programmeCodeMapping.entries) {
      final code = entry.key;
      final full = entry.value.toUpperCase();
      if (s == full || s.contains(full) || full.contains(s)) {
        return code;
      }
    }

    // FOCS programmes -> standard 3-letter codes
    if (s.contains('SOFTWARE ENGINEERING') && !s.contains('DEPT')) return 'RSW';
    if (s.contains('SOFTWARE SYSTEM') && !s.contains('DEPT')) return 'RSD';
    if (s.contains('DATA SCIENCE') && !s.contains('DEPT')) return 'RDS';
    if (s.contains('INFORMATION SECURITY') || s.contains('(RIS)')) return 'RIS';
    if (s.contains('INTERACTIVE') || s.contains('(RIT)')) return 'RIT';
    if (s.contains('INTERNET TECHNOLOGY')) return 'RIT';
    if (s.contains('ENTERPRISE INFORMATION')) return 'REI';
    if (s.contains('COMPUTER SCIENCE') && !s.contains('DEPT') && !s.contains('DEPARTMENT')) return 'RCS';
    if (s.contains('(RAC)') || (s.contains('ACCOUNT') && !s.contains('DEPT') && !s.contains('DEPARTMENT'))) return 'RAC';
    if (s.contains('FOUNDATION IN SCIENCE')) return 'FSC';
    if (s.contains('FOUNDATION IN ARTS')) return 'FAR';
    if (s.contains('FOUNDATION IN ACCOUNTING')) return 'FAC';
    if (s.contains('FOUNDATION IN BUSINESS')) return 'FBA';
    if (s.contains('DIPLOMA IN COMPUTER SCIENCE')) return 'DCS';
    if (s.contains('DIPLOMA IN INFORMATION TECH')) return 'DIT';
    if (s.contains('DIPLOMA IN INFORMATION SYS')) return 'DIS';

    // Departments: Clean, readable, professional department labels without "Department of "
    if (s.contains('MATHEMATICAL AND DATA') || s.contains('MATH AND DATA')) return 'Math & Data Science';
    if (s.contains('INFORMATION AND COMMUNICATION') || s.contains('ICT')) return 'Information & Comm. Tech (ICT)';
    if (s.contains('SOFTWARE ENGINEERING')) return 'Software Engineering';
    if (s.contains('COMPUTER SCIENCE')) return 'Computer Science';
    if (s.contains('ACCOUNTANCY')) return 'Accountancy';
    if (s.contains('FINANCE')) return 'Finance';
    if (s.contains('BUSINESS STUDIES')) return 'Business Studies';
    if (s.contains('MARKETING')) return 'Marketing';
    if (s.contains('ECONOMICS')) return 'Economics';
    if (s.contains('PHYSICAL AND MATHEMATICAL')) return 'Physical & Math Science';
    if (s.contains('BIOLOGICAL SCIENCE')) return 'Biological Science';
    if (s.contains('SPORTS AND EXERCISE')) return 'Sports & Exercise Science';
    if (s.contains('MECHANICAL ENGINEERING')) return 'Mechanical Eng.';
    if (s.contains('ELECTRICAL AND ELECTRONICS')) return 'EE Engineering';
    if (s.contains('CIVIL ENGINEERING')) return 'Civil Eng.';
    if (s.contains('CREATIVE ARTS')) return 'Creative Arts';
    if (s.contains('SOCIAL SCIENCE')) return 'Social Science';
    if (s.contains('HOSPITALITY')) return 'Hospitality Mgt.';
    if (s.contains('PRE-UNIVERSITY')) return 'Pre-University';

    // Fallback: strip leading "Department of " / "Dept. of "
    final cleaned = raw.replaceAll(RegExp(r'^(Department|Dept\.)\s+of\s+', caseSensitive: false), '').trim();
    return cleaned.isNotEmpty ? cleaned : raw.trim();
  }

  String _selectedRole = 'ALL';
  String _selectedFaculty = 'ALL';
  String _selectedProgramme = 'ALL';
  String _selectedStatus = 'ALL';
  String _sortColumn = 'Institutional ID';
  bool _sortAscending = true;
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDirectory();
    });
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), _loadDirectory);
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedRole = 'ALL';
      _selectedFaculty = 'ALL';
      _selectedProgramme = 'ALL';
      _selectedStatus = 'ALL';
    });
    _loadDirectory();
  }

  bool get _isDirectoryFiltered =>
      _searchController.text.trim().isNotEmpty ||
      _selectedRole != 'ALL' ||
      _selectedFaculty != 'ALL' ||
      _selectedProgramme != 'ALL' ||
      _selectedStatus != 'ALL';

  void _loadDirectory() {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    profileProvider.fetchInstitutionalDirectory(
      role: _selectedRole == 'ALL' ? null : _selectedRole,
      status: _selectedStatus == 'ALL' ? null : _selectedStatus,
      search: _searchController.text.trim(),
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // ─── TEMPLATE & EXPORT DOWNLOAD HELPERS ────────────────────────────────────


  Future<void> _downloadExcelTemplate(String role) async {
    try {
      final authProv = Provider.of<AuthProvider>(context, listen: false);
      final bytes = await authProv.apiClient.getBytes(
        ApiConstants.adminDirectoryTemplateExcel,
        queryParams: {'role': role},
      );
      final filename = role == 'LECTURER'
          ? 'TAR_UMT_Lecturer_Directory_Template.xlsx'
          : 'TAR_UMT_Student_Directory_Template.xlsx';
      _triggerBinaryDownload(
        bytes,
        filename,
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (mounted) AdminToast.showSuccess(context, '$role Excel template downloaded: $filename');
    } catch (e) {
      if (mounted) AdminToast.showError(context, 'Failed to download Excel template. Please try again.');
    }
  }

  Future<void> _exportDirectory() async {
    try {
      final authProv = Provider.of<AuthProvider>(context, listen: false);
      final query = <String, dynamic>{};
      if (_selectedRole != 'ALL') query['role'] = _selectedRole;
      if (_selectedStatus != 'ALL') query['status'] = _selectedStatus;
      if (_selectedFaculty != 'ALL') query['faculty'] = _selectedFaculty;
      if (_selectedProgramme != 'ALL') query['programme'] = _selectedProgramme;
      if (_searchController.text.trim().isNotEmpty) query['search'] = _searchController.text.trim();

      final bytes = await authProv.apiClient.getBytes(
        ApiConstants.adminDirectoryExport,
        queryParams: query,
      );
      final dateStr = DateTime.now().toIso8601String().substring(0, 10).replaceAll('-', '');
      final filename = 'TAR_UMT_Directory_Export_$dateStr.csv';
      _triggerBinaryDownload(bytes, filename, mimeType: 'text/csv');
      if (mounted) AdminToast.showSuccess(context, 'Directory export completed: $filename downloaded.');
    } catch (e) {
      if (mounted) AdminToast.showError(context, 'Failed to export directory: $e');
    }
  }

  // ─── ADD STUDENT MODAL CARD ────────────────────────────────────────────────

  void _showAddStudentDialog() {
    final formKey = GlobalKey<FormState>();
    final fullNameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    int registrationYear = DateTime.now().year;
    int yearOfStudy = 1;
    String campus = AcademicDirectory.campuses.first;

    List<Map<String, dynamic>> availableFaculties = AcademicDirectory.getFacultiesForCampus(campus);
    String selectedFaculty = availableFaculties.isNotEmpty
        ? availableFaculties.first['name'] as String
        : AcademicDirectory.faculties.first['name'] as String;

    List<String> availablePrograms = AcademicDirectory.getProgrammesForCampusAndFaculty(campus, selectedFaculty);
    String selectedProgram = availablePrograms.isNotEmpty ? availablePrograms.first : '';

    AdminModalCard.show(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          void updateCampus(String newCampus) {
            campus = newCampus;
            availableFaculties = AcademicDirectory.getFacultiesForCampus(campus);
            if (!availableFaculties.any((f) => f['name'] == selectedFaculty) && availableFaculties.isNotEmpty) {
              selectedFaculty = availableFaculties.first['name'] as String;
            }
            availablePrograms = AcademicDirectory.getProgrammesForCampusAndFaculty(campus, selectedFaculty);
            if (!availablePrograms.contains(selectedProgram) && availablePrograms.isNotEmpty) {
              selectedProgram = availablePrograms.first;
            }
          }

          void updateFaculty(String newFaculty) {
            selectedFaculty = newFaculty;
            availablePrograms = AcademicDirectory.getProgrammesForCampusAndFaculty(campus, selectedFaculty);
            if (!availablePrograms.contains(selectedProgram) && availablePrograms.isNotEmpty) {
              selectedProgram = availablePrograms.first;
            }
          }

          return AdminModalCard(
            title: 'Pre-Register Student',
            subtitle: 'Add a verified TAR UMT student identity to the institutional eligibility directory.',
            icon: Icons.school_rounded,
            iconColor: const Color(0xFF2563EB),
            iconBgColor: const Color(0xFFEFF6FF),
            content: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Info Banner
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.verified_outlined, color: Color(0xFF2563EB), size: 18),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Pre-registered students can self-register using their university email (@student.tarc.edu.my). Their faculty, programme, and student ID will be authoritatively linked.',
                            style: TextStyle(fontSize: 12, color: Color(0xFF1E40AF), height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  ResponsiveFormFieldRow(
                    first: TextFormField(
                      controller: fullNameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Full Name *',
                        hintText: 'e.g. Tan Wei Ren',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Full name is required' : null,
                    ),
                    second: TextFormField(
                      controller: emailCtrl,
                      decoration: InputDecoration(
                        labelText: 'University Student Email *',
                        hintText: 'e.g. tanwr-wm23@student.tarc.edu.my',
                        helperText: 'Must end with @student.tarc.edu.my',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      validator: (v) {
                        final email = v?.trim().toLowerCase() ?? '';
                        if (email.isEmpty) return 'Email is required';
                        if (!email.endsWith('@student.tarc.edu.my')) {
                          return "Must end with '@student.tarc.edu.my'";
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(height: 14),

                  ResponsiveFormFieldRow(
                    first: AppDropdownFormField<int>(
                      key: ValueKey('dir_reg_year_$registrationYear'),
                      labelText: 'Intake / Admission Year *',
                      initialValue: registrationYear,
                      items: [2026, 2025, 2024, 2023, 2022].map((y) {
                        return AppDropdownItem(value: y, label: '$y Intake');
                      }).toList(),
                      onSelectionChanged: (val) => setDialogState(() => registrationYear = val),
                    ),
                    second: AppDropdownFormField<String>(
                      key: ValueKey('dir_stu_campus_$campus'),
                      labelText: 'Campus *',
                      initialValue: campus,
                      items: AcademicDirectory.campuses.map((c) => AppDropdownItem(value: c, label: c)).toList(),
                      onSelectionChanged: (val) => setDialogState(() => updateCampus(val)),
                    ),
                  ),
                  const SizedBox(height: 14),

                  ResponsiveFormFieldRow(
                    first: AppDropdownFormField<String>(
                      key: ValueKey('dir_stu_fac_${campus}_$selectedFaculty'),
                      labelText: 'Faculty *',
                      initialValue: selectedFaculty,
                      items: availableFaculties.map((f) {
                        final name = f['name'] as String;
                        return AppDropdownItem(value: name, label: name);
                      }).toList(),
                      onSelectionChanged: (val) => setDialogState(() => updateFaculty(val)),
                    ),
                    second: AppDropdownFormField<String>(
                      key: ValueKey('dir_stu_prog_${campus}_${selectedFaculty}_$selectedProgram'),
                      labelText: 'Programme *',
                      initialValue: selectedProgram,
                      items: availablePrograms.map((p) {
                        return AppDropdownItem(value: p, label: AcademicDirectory.formatProgrammeDisplay(p));
                      }).toList(),
                      onSelectionChanged: (val) => setDialogState(() => selectedProgram = val),
                    ),
                  ),
                  const SizedBox(height: 14),

                  ResponsiveFormFieldRow(
                    first: AppDropdownFormField<int>(
                      key: ValueKey('dir_stu_yos_$yearOfStudy'),
                      labelText: 'Year of Study *',
                      initialValue: yearOfStudy,
                      items: const [
                        AppDropdownItem(value: 1, label: 'Year 1'),
                        AppDropdownItem(value: 2, label: 'Year 2'),
                        AppDropdownItem(value: 3, label: 'Year 3'),
                      ],
                      onSelectionChanged: (val) => setDialogState(() => yearOfStudy = val),
                    ),
                    second: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.auto_awesome, size: 18, color: Color(0xFF2563EB)),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Student ID is auto-generated as a 7-digit identifier (YYNNNNN) upon creation.',
                              style: TextStyle(fontSize: 11.5, color: Color(0xFF1E40AF), fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(dialogCtx),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF475569),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () async {
                  if (formKey.currentState?.validate() != true) return;
                  final profileProv = Provider.of<ProfileProvider>(context, listen: false);

                  final nav = Navigator.of(dialogCtx);

                  final payload = {
                    'full_name': fullNameCtrl.text.trim(),
                    'email': emailCtrl.text.trim().toLowerCase(),
                    'registration_year': registrationYear,
                    'faculty': selectedFaculty,
                    'program': selectedProgram,
                    'year_of_study': yearOfStudy,
                    'campus': campus,
                  };

                  final success = await profileProv.addDirectoryStudent(payload);
                  nav.pop();
                  if (!mounted) return;
                  if (success) {
                    AdminToast.showSuccess(context, 'Student pre-registered successfully!');
                  } else {
                    AdminToast.showError(context, profileProv.errorMessage ?? 'Failed to pre-register student');
                  }
                  _loadDirectory();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Pre-Register Student'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ─── ADD LECTURER MODAL CARD ───────────────────────────────────────────────

  void _showAddLecturerDialog() {
    final formKey = GlobalKey<FormState>();
    final fullNameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final staffIdCtrl = TextEditingController();
    String campus = AcademicDirectory.campuses.first;

    List<Map<String, dynamic>> availableFaculties = AcademicDirectory.getFacultiesForCampus(campus);
    String selectedFaculty = availableFaculties.isNotEmpty
        ? availableFaculties.first['name'] as String
        : AcademicDirectory.faculties.first['name'] as String;

    List<String> availableDepts = AcademicDirectory.getDepartmentsForFaculty(selectedFaculty);
    String selectedDept = availableDepts.isNotEmpty ? availableDepts.first : '';

    AdminModalCard.show(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          void updateCampus(String newCampus) {
            campus = newCampus;
            availableFaculties = AcademicDirectory.getFacultiesForCampus(campus);
            if (!availableFaculties.any((f) => f['name'] == selectedFaculty) && availableFaculties.isNotEmpty) {
              selectedFaculty = availableFaculties.first['name'] as String;
            }
            availableDepts = AcademicDirectory.getDepartmentsForFaculty(selectedFaculty);
            if (!availableDepts.contains(selectedDept) && availableDepts.isNotEmpty) {
              selectedDept = availableDepts.first;
            }
          }

          void updateFaculty(String newFaculty) {
            selectedFaculty = newFaculty;
            availableDepts = AcademicDirectory.getDepartmentsForFaculty(selectedFaculty);
            if (!availableDepts.contains(selectedDept) && availableDepts.isNotEmpty) {
              selectedDept = availableDepts.first;
            }
          }

          return AdminModalCard(
            title: 'Pre-Register Lecturer',
            subtitle: 'Authorize a TAR UMT faculty member in the institutional eligibility directory.',
            icon: Icons.person_add_alt_1_rounded,
            iconColor: const Color(0xFFD97706),
            iconBgColor: const Color(0xFFFEF3C7),
            content: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.verified_outlined, color: Color(0xFFB45309), size: 18),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Pre-registered lecturers can sign up using their university email (@tarc.edu.my). Once verified, their account status is set to active upon administrator approval.',
                            style: TextStyle(fontSize: 12, color: Color(0xFF92400E), height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  TextFormField(
                    controller: fullNameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Lecturer Full Name *',
                      hintText: 'e.g. Sarah Tan Mei Ling',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Full name is required' : null,
                  ),
                  const SizedBox(height: 14),

                  ResponsiveFormFieldRow(
                    first: TextFormField(
                      controller: emailCtrl,
                      decoration: InputDecoration(
                        labelText: 'Lecturer Email *',
                        hintText: 'e.g. sarahtan@tarc.edu.my or lecturer@gmail.com',
                        helperText: 'Accepts @tarc.edu.my or @gmail.com',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      validator: (v) {
                        final email = v?.trim().toLowerCase() ?? '';
                        if (email.isEmpty) return 'Email is required';
                        if (!email.endsWith('@tarc.edu.my') && !email.endsWith('@gmail.com')) {
                          return "Must end with '@tarc.edu.my' or '@gmail.com'";
                        }
                        return null;
                      },
                    ),
                    second: TextFormField(
                      controller: staffIdCtrl,
                      decoration: InputDecoration(
                        labelText: 'Staff ID Number *',
                        hintText: 'e.g. STF0891',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Staff ID is required' : null,
                    ),
                  ),
                  const SizedBox(height: 14),

                  ResponsiveFormFieldRow(
                    first: AppDropdownFormField<String>(
                      key: ValueKey('dir_lec_campus_$campus'),
                      labelText: 'Campus *',
                      initialValue: campus,
                      items: AcademicDirectory.campuses.map((c) => AppDropdownItem(value: c, label: c)).toList(),
                      onSelectionChanged: (val) => setDialogState(() => updateCampus(val)),
                    ),
                    second: AppDropdownFormField<String>(
                      key: ValueKey('dir_lec_fac_${campus}_$selectedFaculty'),
                      labelText: 'Faculty *',
                      initialValue: selectedFaculty,
                      items: availableFaculties.map((f) {
                        final name = f['name'] as String;
                        return AppDropdownItem(value: name, label: name);
                      }).toList(),
                      onSelectionChanged: (val) => setDialogState(() => updateFaculty(val)),
                    ),
                  ),
                  const SizedBox(height: 14),

                  AppDropdownFormField<String>(
                    key: ValueKey('dir_lec_dept_${selectedFaculty}_$selectedDept'),
                    labelText: 'Department *',
                    initialValue: selectedDept,
                    items: availableDepts.map((d) {
                      return AppDropdownItem(value: d, label: d);
                    }).toList(),
                    onSelectionChanged: (val) => setDialogState(() => selectedDept = val),
                  ),
                ],
              ),
            ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(dialogCtx),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF475569),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () async {
                  if (formKey.currentState?.validate() != true) return;
                  final profileProv = Provider.of<ProfileProvider>(context, listen: false);

                  final nav = Navigator.of(dialogCtx);

                  final payload = {
                    'full_name': fullNameCtrl.text.trim(),
                    'email': emailCtrl.text.trim().toLowerCase(),
                    'staff_id': staffIdCtrl.text.trim(),
                    'faculty': selectedFaculty,
                    'department': selectedDept,
                    'campus': campus,
                  };

                  final success = await profileProv.addDirectoryLecturer(payload);
                  nav.pop();
                  if (!mounted) return;
                  if (success) {
                    AdminToast.showSuccess(context, 'Lecturer pre-registered successfully!');
                  } else {
                    AdminToast.showError(context, profileProv.errorMessage ?? 'Failed to pre-register lecturer');
                  }
                  _loadDirectory();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD97706),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Pre-Register Lecturer'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ─── CSV IMPORT MODAL CARD & SUMMARY ───────────────────────────────────────

  void _showCsvImportDialog() {
    String targetRole = 'STUDENT';
    final csvTextCtrl = TextEditingController();
    String? selectedFileName;
    List<int>? selectedFileBytes;

    AdminModalCard.show(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AdminModalCard(
          title: 'Import Directory Records from CSV',
          subtitle: 'Bulk pre-register students or faculty into the institutional eligibility directory.',
          icon: Icons.upload_file_rounded,
          iconColor: const Color(0xFF10B981),
          iconBgColor: const Color(0xFFECFDF5),
          maxWidth: 720,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Target Role Switcher & Template Shortcut
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Students (@student.tarc.edu.my)')),
                      selected: targetRole == 'STUDENT',
                      onSelected: (val) => setDialogState(() => targetRole = 'STUDENT'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Lecturers (@tarc.edu.my)')),
                      selected: targetRole == 'LECTURER',
                      onSelected: (val) => setDialogState(() => targetRole = 'LECTURER'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Template download area
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.download_rounded, color: Color(0xFF2563EB), size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        targetRole == 'STUDENT'
                            ? 'Download the TAR UMT Student Directory template (.xlsx) to get started.'
                            : 'Download the TAR UMT Lecturer Directory template (.xlsx) to get started.',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF334155)),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _downloadExcelTemplate(targetRole),
                      child: const Text('Download Excel', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // File Selection (.csv or .xlsx)
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final files = await FilePicker.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['csv', 'xlsx'],
                    );
                    if (files.isNotEmpty) {
                      final file = files.first;
                      final bytes = await file.readAsBytes();
                      if (bytes.isNotEmpty) {
                        final isXlsx = file.name.toLowerCase().endsWith('.xlsx');
                        setDialogState(() {
                          selectedFileName = file.name;
                          selectedFileBytes = bytes;
                          // Only pre-fill text area for CSV
                          if (!isXlsx) {
                            csvTextCtrl.text = utf8.decode(bytes, allowMalformed: true);
                          } else {
                            csvTextCtrl.text = '';
                          }
                        });
                      }
                    }
                  } catch (e) {
                    if (mounted) {
                      AdminToast.showError(context, 'File selection error: $e');
                    }
                  }
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  side: BorderSide(color: selectedFileName != null ? const Color(0xFF10B981) : const Color(0xFFCBD5E1)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: Icon(
                  selectedFileName != null ? Icons.check_circle_rounded : Icons.attach_file_rounded,
                  color: selectedFileName != null ? const Color(0xFF10B981) : const Color(0xFF64748B),
                ),
                label: Text(
                  selectedFileName != null ? 'Selected: $selectedFileName (${selectedFileBytes?.length ?? 0} bytes)' : 'Choose .CSV or .XLSX File to Upload',
                  style: TextStyle(
                    fontWeight: selectedFileName != null ? FontWeight.bold : FontWeight.normal,
                    color: selectedFileName != null ? const Color(0xFF047857) : const Color(0xFF334155),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              const Text('Or Paste CSV Content Directly:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
              const SizedBox(height: 6),
              TextField(
                controller: csvTextCtrl,
                maxLines: 6,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                decoration: InputDecoration(
                  hintText: targetRole == 'STUDENT'
                      ? 'role,full_name,student_id,university_email,year_of_study\nSTUDENT,Alice Tan,2500002,alicetan@student.tarc.edu.my,1'
                      : 'role,title,full_name,staff_id,university_email,department_name\nLECTURER,Dr.,Sarah Tan,STF0891,sarahtan@tarc.edu.my,Department of Computer Science',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              onPressed: () async {
                final content = csvTextCtrl.text.trim();
                if (content.isEmpty && selectedFileBytes == null) {
                  AdminToast.showError(context, 'Please select a CSV or Excel file, or paste content.');
                  return;
                }

                final bytes = selectedFileBytes ?? utf8.encode(content);
                final filename = selectedFileName ?? '${targetRole.toLowerCase()}_import.csv';

                final profileProv = Provider.of<ProfileProvider>(context, listen: false);
                final nav = Navigator.of(dialogCtx);

                final res = await profileProv.importDirectoryCsv(
                  fileBytes: bytes,
                  filename: filename,
                  role: targetRole,
                );

                nav.pop();
                _showImportSummaryDialog(res);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Start Import'),
            ),
          ],
        ),
      ),
    );
  }

  void _showImportSummaryDialog(Map<String, dynamic> res) {
    final total = res['total_rows'] ?? res['imported_count'] ?? 0;
    final successful = res['successful_rows'] ?? res['imported_count'] ?? 0;
    final failed = res['failed_rows'] ?? res['skipped_count'] ?? 0;
    final rawErrors = res['row_level_errors'] ?? res['skipped_records'] ?? [];
    final errors = (rawErrors as List).cast<Map<String, dynamic>>();

    AdminModalCard.show(
      context: context,
      builder: (ctx) => AdminModalCard(
        title: 'CSV Import Summary',
        subtitle: 'Review the outcome of your institutional directory import batch.',
        icon: successful > 0 ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
        iconColor: successful > 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
        iconBgColor: successful > 0 ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
        maxWidth: 620,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // KPI Summary Row
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        const Text('Total Processed', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                        const SizedBox(height: 4),
                        Text('$total', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Column(
                      children: [
                        const Text('Successful', style: TextStyle(fontSize: 12, color: Color(0xFF065F46))),
                        const SizedBox(height: 4),
                        Text('$successful', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF059669))),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                    decoration: BoxDecoration(
                      color: failed > 0 ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: failed > 0 ? const Color(0xFFFECACA) : const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        Text('Failed / Skipped', style: TextStyle(fontSize: 12, color: failed > 0 ? const Color(0xFF991B1B) : const Color(0xFF64748B))),
                        const SizedBox(height: 4),
                        Text('$failed', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: failed > 0 ? const Color(0xFFDC2626) : const Color(0xFF64748B))),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Row-level error listing
            if (errors.isNotEmpty) ...[
              const Text('Row-Level Exceptions:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 220),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: errors.length,
                  separatorBuilder: (ctx, idx) => const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  itemBuilder: (ctx, idx) {
                    final err = errors[idx];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Row ${err['row'] ?? idx + 2}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFB91C1C)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (err['email'] != null)
                                  Text(err['email'], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                                Text(
                                  err['reason'] ?? 'Validation failure',
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'All directory records in this batch satisfied university verification rules.',
                        style: TextStyle(fontSize: 12.5, color: Color(0xFF15803D)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Dismiss'),
          ),
        ],
      ),
    );
  }

  // ─── TOGGLE STATUS ──────────────────────────────────────────────────────────

  void _showToggleStatusDialog(Map<String, dynamic> entry) {
    final entryId = entry['id'] as int;
    final currentStatus = entry['status'] ?? 'ELIGIBLE';
    final targetStatus = currentStatus == 'ELIGIBLE' ? 'DISABLED' : 'ELIGIBLE';
    final isDisabling = targetStatus == 'DISABLED';
    final name = entry['full_name'] ?? 'User';

    if (isDisabling) {
      AdminConfirmDialog.showDisableEligibility(
        context,
        name: name,
        onConfirm: () => _executeToggleEligibility(entryId, targetStatus, isDisabling),
      );
    } else {
      AdminConfirmDialog.showEnableEligibility(
        context,
        name: name,
        onConfirm: () => _executeToggleEligibility(entryId, targetStatus, isDisabling),
      );
    }
  }

  Future<void> _executeToggleEligibility(int entryId, String targetStatus, bool isDisabling) async {
    final profileProv = Provider.of<ProfileProvider>(context, listen: false);
    final success = await profileProv.toggleDirectoryStatus(entryId, targetStatus);
    if (!mounted) return;
    if (success) {
      if (isDisabling) {
        AdminToast.showSuccess(
          context,
          'University sign-up eligibility disabled for this record.',
          title: 'Eligibility Disabled',
        );
      } else {
        AdminToast.showSuccess(
          context,
          'This member is now eligible for university sign-up.',
          title: 'Eligibility Updated',
        );
      }
    } else {
      AdminToast.showError(
        context,
        profileProv.errorMessage ?? 'Failed to update eligibility status.',
        title: 'Update Failed',
      );
    }
    // In-place update handled by profileProv.toggleDirectoryStatus without page jump
  }

  void _showViewEntryDetails(Map<String, dynamic> entry) {
    final status = entry['status'] ?? 'ELIGIBLE';
    final role = entry['role_name'] ?? 'STUDENT';
    final isStudent = role == 'STUDENT';

    AdminModalCard.show(
      context: context,
      builder: (dialogCtx) => AdminModalCard(
        title: entry['full_name'] ?? 'Directory Record',
        subtitle: entry['email'] ?? '',
        icon: isStudent ? Icons.school_rounded : Icons.psychology_rounded,
        iconColor: isStudent ? const Color(0xFF2563EB) : const Color(0xFFD97706),
        iconBgColor: isStudent ? const Color(0xFFEFF6FF) : const Color(0xFFFEF3C7),
        maxWidth: 480,
        content: Column(
          children: [
            _buildDetailRow('Institutional ID', entry['institutional_id'] ?? '—'),
            _buildDetailRow('System Role', role),
            _buildDetailRow('Status', status),
            _buildDetailRow('Faculty', entry['faculty'] ?? '—'),
            if (entry['program'] != null)
              _buildDetailRow('Programme', entry['program']),
            if (entry['department'] != null)
              _buildDetailRow('Department', entry['department']),
            _buildDetailRow('Campus', entry['campus'] ?? 'Main Campus (Kuala Lumpur)'),
            _buildDetailRow('Pre-Registered', entry['created_at']?.toString().substring(0, 10) ?? '—'),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showEditEntryDetails(Map<String, dynamic> entry) {
    final formKey = GlobalKey<FormState>();
    final fullNameCtrl = TextEditingController(
        text: NameFormatter.stripAcademicTitle(entry['full_name'] ?? ''));

    final roleId = entry['role_id'] ?? 1;
    final isStudent = roleId == 1;

    // Resolve canonical faculty
    String? resolvedFaculty =
        AcademicDirectory.resolveCanonicalFacultyName(entry['faculty']);

    // Campus
    String selectedCampus =
        AcademicDirectory.campuses.contains(entry['campus'])
            ? entry['campus'] as String
            : AcademicDirectory.campuses.first;

    // Faculties for initial campus
    List<Map<String, dynamic>> availableFaculties =
        AcademicDirectory.getFacultiesForCampus(selectedCampus);
    String selectedFaculty = resolvedFaculty ??
        (availableFaculties.isNotEmpty
            ? availableFaculties.first['name'] as String
            : AcademicDirectory.faculties.first['name'] as String);

    // Programme / Department
    String? selectedProgram;
    String? selectedDepartment;

    if (isStudent) {
      selectedProgram = AcademicDirectory.resolveCanonicalProgrammeName(
          entry['program'],
          facultyName: selectedFaculty,
          campus: selectedCampus);
      final progs = AcademicDirectory.getProgrammesForFaculty(selectedFaculty,
          campus: selectedCampus);
      if (selectedProgram == null && progs.isNotEmpty) {
        selectedProgram = progs.first;
      }
    } else {
      selectedDepartment = AcademicDirectory.resolveCanonicalDepartmentName(
          entry['department'],
          facultyName: selectedFaculty);
      final depts = AcademicDirectory.getDepartmentsForFaculty(selectedFaculty);
      if (selectedDepartment == null && depts.isNotEmpty) {
        selectedDepartment = depts.first;
      }
    }

    int yearOfStudy =
        int.tryParse(entry['year_of_study']?.toString() ?? '') ?? 1;
    if (yearOfStudy < 1 || yearOfStudy > 6) yearOfStudy = 1;

    const validStatuses = ['ELIGIBLE', 'REGISTERED', 'DISABLED', 'INACTIVE'];
    String selectedStatus =
        (entry['status'] ?? 'ELIGIBLE').toString().toUpperCase();
    if (!validStatuses.contains(selectedStatus)) selectedStatus = 'ELIGIBLE';

    OutlineInputBorder roundBorder(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c));

    Widget readOnlyField(String label, String value) => TextFormField(
          initialValue: value,
          readOnly: true,
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Icons.lock_outline,
                size: 16, color: Color(0xFF94A3B8)),
            filled: true,
            fillColor: const Color(0xFFF1F5F9),
            border: roundBorder(const Color(0xFFCBD5E1)),
            enabledBorder: roundBorder(const Color(0xFFCBD5E1)),
            focusedBorder: roundBorder(const Color(0xFFCBD5E1)),
          ),
        );

    AdminModalCard.show(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final programmesForFaculty = isStudent
              ? AcademicDirectory.getProgrammesForFaculty(selectedFaculty,
                  campus: selectedCampus)
              : <String>[];
          final departmentsForFaculty = !isStudent
              ? AcademicDirectory.getDepartmentsForFaculty(selectedFaculty)
              : <String>[];

          return AdminModalCard(
            title: 'Edit Directory Record',
            subtitle: 'Update institutional details for ${entry['full_name']}',
            icon: Icons.edit_note_rounded,
            iconColor: const Color(0xFFD97706),
            iconBgColor: const Color(0xFFFEF3C7),
            maxWidth: 540,
            content: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Row 1: Institutional ID (locked) + University Email (locked)
                  Row(
                    children: [
                      Expanded(
                          child: readOnlyField(
                              isStudent ? 'Student ID' : 'Staff ID',
                              entry['institutional_id'] ?? '—')),
                      const SizedBox(width: 12),
                      Expanded(
                          child: readOnlyField(
                              'University Email', entry['email'] ?? '—')),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Row 2: Full Name
                  TextFormField(
                    controller: fullNameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Full Name *',
                      prefixIcon: const Icon(Icons.badge_outlined),
                      border: roundBorder(const Color(0xFFCBD5E1)),
                      enabledBorder: roundBorder(const Color(0xFFCBD5E1)),
                      focusedBorder: roundBorder(const Color(0xFF2563EB)),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty)
                            ? 'Full name is required'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  // Row 3: Campus + Faculty
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Campus *',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF475569))),
                            const SizedBox(height: 4),
                            AppDropdown<String>(
                              value: selectedCampus,
                              items: AcademicDirectory.campuses
                                  .map((c) =>
                                      AppDropdownItem(value: c, label: c))
                                  .toList(),
                              onChanged: (val) {
                                setDlgState(() {
                                  selectedCampus = val;
                                  availableFaculties =
                                      AcademicDirectory.getFacultiesForCampus(
                                          val);
                                  selectedFaculty = availableFaculties.isNotEmpty
                                      ? availableFaculties.first['name'] as String
                                      : AcademicDirectory.faculties.first['name']
                                          as String;
                                  if (isStudent) {
                                    final progs =
                                        AcademicDirectory.getProgrammesForFaculty(
                                            selectedFaculty,
                                            campus: selectedCampus);
                                    selectedProgram =
                                        progs.isNotEmpty ? progs.first : null;
                                  } else {
                                    final depts =
                                        AcademicDirectory.getDepartmentsForFaculty(
                                            selectedFaculty);
                                    selectedDepartment =
                                        depts.isNotEmpty ? depts.first : null;
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Faculty *',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF475569))),
                            const SizedBox(height: 4),
                            AppDropdown<String>(
                              value: selectedFaculty,
                              items: availableFaculties
                                  .map((f) => AppDropdownItem(
                                      value: f['name'] as String,
                                      label: f['name'] as String))
                                  .toList(),
                              onChanged: (val) {
                                setDlgState(() {
                                  selectedFaculty = val;
                                  if (isStudent) {
                                    final progs =
                                        AcademicDirectory.getProgrammesForFaculty(
                                            val,
                                            campus: selectedCampus);
                                    selectedProgram =
                                        progs.isNotEmpty ? progs.first : null;
                                  } else {
                                    final depts =
                                        AcademicDirectory.getDepartmentsForFaculty(
                                            val);
                                    selectedDepartment =
                                        depts.isNotEmpty ? depts.first : null;
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Row 4: Programme/Department + Year of Study (student) or status
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(isStudent ? 'Programme *' : 'Department',
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF475569))),
                            const SizedBox(height: 4),
                            if (isStudent) ...[
                              if (programmesForFaculty.isEmpty)
                                TextFormField(
                                  initialValue: selectedProgram ?? '',
                                  decoration: InputDecoration(
                                      hintText: 'Programme code',
                                      border:
                                          roundBorder(const Color(0xFFCBD5E1))),
                                  onChanged: (v) => selectedProgram = v,
                                )
                              else
                                AppDropdown<String>(
                                  value: programmesForFaculty
                                          .contains(selectedProgram)
                                      ? selectedProgram!
                                      : programmesForFaculty.first,
                                  items: programmesForFaculty
                                      .map((p) =>
                                          AppDropdownItem(value: p, label: p))
                                      .toList(),
                                  onChanged: (val) =>
                                      setDlgState(() => selectedProgram = val),
                                ),
                            ] else ...[
                              if (departmentsForFaculty.isEmpty)
                                TextFormField(
                                  initialValue: selectedDepartment ?? '',
                                  decoration: InputDecoration(
                                      hintText: 'Enter department',
                                      border:
                                          roundBorder(const Color(0xFFCBD5E1))),
                                  onChanged: (v) => selectedDepartment = v,
                                )
                              else
                                AppDropdown<String>(
                                  value: departmentsForFaculty
                                          .contains(selectedDepartment)
                                      ? selectedDepartment!
                                      : departmentsForFaculty.first,
                                  items: departmentsForFaculty
                                      .map((d) =>
                                          AppDropdownItem(value: d, label: d))
                                      .toList(),
                                  onChanged: (val) =>
                                      setDlgState(() => selectedDepartment = val),
                                ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(isStudent ? 'Year of Study' : 'Status *',
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF475569))),
                            const SizedBox(height: 4),
                            if (isStudent)
                              AppDropdown<int>(
                                value: yearOfStudy,
                                items: List.generate(
                                    6,
                                    (i) => AppDropdownItem(
                                        value: i + 1, label: 'Year ${i + 1}')),
                                onChanged: (val) =>
                                    setDlgState(() => yearOfStudy = val),
                              )
                            else
                              AppDropdown<String>(
                                value: selectedStatus,
                                items: const [
                                  AppDropdownItem(
                                      value: 'ELIGIBLE', label: 'Eligible'),
                                  AppDropdownItem(
                                      value: 'REGISTERED', label: 'Registered'),
                                  AppDropdownItem(
                                      value: 'DISABLED', label: 'Disabled'),
                                  AppDropdownItem(
                                      value: 'INACTIVE', label: 'Inactive'),
                                ],
                                onChanged: (val) =>
                                    setDlgState(() => selectedStatus = val),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  // Student: Status row
                  if (isStudent) ...[
                    const SizedBox(height: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Status *',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF475569))),
                        const SizedBox(height: 4),
                        AppDropdown<String>(
                          value: selectedStatus,
                          items: const [
                            AppDropdownItem(value: 'ELIGIBLE', label: 'Eligible'),
                            AppDropdownItem(
                                value: 'REGISTERED', label: 'Registered'),
                            AppDropdownItem(value: 'DISABLED', label: 'Disabled'),
                            AppDropdownItem(value: 'INACTIVE', label: 'Inactive'),
                          ],
                          onChanged: (val) =>
                              setDlgState(() => selectedStatus = val),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(dialogCtx),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF475569),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () async {
                  if (formKey.currentState?.validate() != true) return;
                  final profileProv =
                      Provider.of<ProfileProvider>(context, listen: false);
                  final nav = Navigator.of(dialogCtx);

                  final payload = <String, dynamic>{
                    'full_name': fullNameCtrl.text.trim(),
                    'campus': selectedCampus,
                    'faculty': selectedFaculty,
                    'status': selectedStatus,
                    if (isStudent) 'program': selectedProgram ?? '',
                    if (isStudent) 'year_of_study': yearOfStudy,
                    if (!isStudent) 'department': selectedDepartment ?? '',
                  };

                  final success = await profileProv.updateDirectoryEntry(
                      entry['id'] as int, payload);
                  nav.pop();
                  if (!mounted) return;
                  if (success) {
                    AdminToast.showSuccess(
                        context, 'Directory record updated successfully.');
                  } else {
                    AdminToast.showError(
                        context,
                        profileProv.errorMessage ??
                            'Failed to update directory entry.');
                  }
                  _loadDirectory();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Save Changes'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = Provider.of<ProfileProvider>(context);
    final entries = profileProvider.directoryEntries;

    final eligibleCount = entries.where((e) => e['status'] == 'ELIGIBLE').length;
    final registeredCount = entries.where((e) => e['status'] == 'REGISTERED' || e['status'] == 'LINKED').length;
    final disabledCount = entries.where((e) => e['status'] == 'DISABLED').length;

    final filteredEntries = entries.where((e) {
      if (_selectedFaculty != 'ALL') {
        final rawFac = (e['faculty'] ?? e['faculty_code'] ?? '').toString();
        final abbr = formatFacultyAbbr(rawFac).toUpperCase();
        final facUpper = rawFac.toUpperCase();
        final selectedUpper = _selectedFaculty.toUpperCase();
        if (abbr != selectedUpper && !facUpper.contains(selectedUpper)) {
          return false;
        }
      }
      if (_selectedProgramme != 'ALL') {
        final prog = (e['program'] ?? '').toString().trim().toUpperCase();
        final dept = (e['department'] ?? '').toString().trim().toUpperCase();
        final filterCode = _selectedProgramme.toUpperCase();
        final filterFullName = (AcademicDirectory.programmeCodeMapping[_selectedProgramme] ?? '').toUpperCase();
        final progAbbr = formatProgAbbr(prog).toUpperCase();

        bool matches = false;
        if (prog.contains(filterCode) || progAbbr == filterCode) {
          matches = true;
        } else if (filterFullName.isNotEmpty && (prog.contains(filterFullName) || filterFullName.contains(prog))) {
          matches = true;
        } else if (dept.isNotEmpty) {
          if (dept.contains(filterCode)) {
            matches = true;
          } else if (filterFullName.isNotEmpty) {
            final keywords = dept.split(RegExp(r'\s+')).where((w) => w.length > 3 && !w.contains('DEPT'));
            for (final kw in keywords) {
              if (filterFullName.contains(kw)) {
                matches = true;
                break;
              }
            }
          }
        }

        if (!matches) {
          return false;
        }
      }
      return true;
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Stat Counters Row
          Row(
            children: [
              _buildStatCard('Total Directory Entries', entries.length.toString(), Icons.folder_shared_outlined, const Color(0xFF2563EB)),
              const SizedBox(width: 14),
              _buildStatCard('Eligible for Sign Up', eligibleCount.toString(), Icons.hourglass_top_rounded, const Color(0xFFD97706)),
              const SizedBox(width: 14),
              _buildStatCard('Registered & Activated', registeredCount.toString(), Icons.verified_user_outlined, const Color(0xFF10B981)),
              const SizedBox(width: 14),
              _buildStatCard('Disabled Access', disabledCount.toString(), Icons.block_outlined, const Color(0xFFEF4444)),
            ],
          ),
          const SizedBox(height: 20),

          // Main Card with Table matching Image 2
          AdminCompactTable<Map<String, dynamic>>(
            title: 'Institutional Directory',
            subtitle: 'Manage students and lecturers of TAR UMT.',
            icon: Icons.account_balance_rounded,
            isLoading: profileProvider.isLoading,
            errorMessage: profileProvider.errorMessage,
            onRefresh: _loadDirectory,
            searchController: _searchController,
            searchHint: 'Search by name, student ID, or email...',
            onSearchChanged: _onSearchChanged,
            emptyTitle: _isDirectoryFiltered ? 'No directory records found' : 'Institutional directory is empty',
            emptySubtitle: _isDirectoryFiltered
                ? 'Try another search or adjust your role and status filters.'
                : 'Pre-register students and lecturers individually or upload an Excel directory file.',
            emptyAction: _isDirectoryFiltered
                ? OutlinedButton.icon(
                    onPressed: _clearFilters,
                    icon: const Icon(Icons.clear_all_rounded, size: 16),
                    label: const Text('Clear Filters'),
                  )
                : ElevatedButton.icon(
                    onPressed: _showAddStudentDialog,
                    icon: const Icon(Icons.person_add_rounded, size: 16),
                    label: const Text('Pre-Register User'),
                  ),
            headerActions: [
              PopupMenuButton<String>(
                tooltip: 'Import Options',
                offset: const Offset(0, 42),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                onSelected: (val) {
                  if (val == 'import_modal') {
                    AdminImportModal.show(context, onImportSuccess: _loadDirectory);
                  } else if (val == 'add_student') {
                    _showAddStudentDialog();
                  } else if (val == 'add_lecturer') {
                    _showAddLecturerDialog();
                  } else if (val == 'csv_dialog') {
                    _showCsvImportDialog();
                  } else if (val == 'export_csv') {
                    _exportDirectory();
                  }
                },
                itemBuilder: (ctx) => const [
                  PopupMenuItem(
                    value: 'import_modal',
                    child: Row(
                      children: [
                        Icon(Icons.file_upload_outlined, size: 16, color: Color(0xFF2563EB)),
                        SizedBox(width: 8),
                        Text('Import CSV / Excel File'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'export_csv',
                    child: Row(
                      children: [
                        Icon(Icons.file_download_outlined, size: 16, color: Color(0xFF475569)),
                        SizedBox(width: 8),
                        Text('Export Directory (CSV)'),
                      ],
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'add_student',
                    child: Row(
                      children: [
                        Icon(Icons.school_outlined, size: 16, color: Color(0xFF2563EB)),
                        SizedBox(width: 8),
                        Text('Pre-Register Single Student'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'add_lecturer',
                    child: Row(
                      children: [
                        Icon(Icons.person_add_alt_1_outlined, size: 16, color: Color(0xFFD97706)),
                        SizedBox(width: 8),
                        Text('Pre-Register Single Lecturer'),
                      ],
                    ),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_upload_outlined, size: 16, color: Colors.white),
                      SizedBox(width: 8),
                      Text(
                        'Import Users (CSV/Excel)',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.arrow_drop_down_rounded, size: 18, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ],
            filterDropdowns: [
              AdminTableDropdownFilter(
                label: 'Role',
                icon: Icons.people_outline_rounded,
                value: _selectedRole,
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('Role: All')),
                  DropdownMenuItem(value: 'STUDENT', child: Text('Role: Students')),
                  DropdownMenuItem(value: 'LECTURER', child: Text('Role: Lecturers')),
                ],
                onChanged: (val) {
                  setState(() => _selectedRole = val ?? 'ALL');
                  _loadDirectory();
                },
              ),
              const SizedBox(width: 8),
              AdminTableDropdownFilter(
                label: 'Faculty',
                icon: Icons.account_balance_outlined,
                value: _selectedFaculty,
                items: [
                  const DropdownMenuItem(value: 'ALL', child: Text('Faculty: All')),
                  ...AcademicDirectory.faculties.map((f) {
                    final code = f['code'] as String;
                    return DropdownMenuItem(
                      value: code,
                      child: Text('Faculty: $code'),
                    );
                  }),
                ],
                onChanged: (val) {
                  setState(() {
                    _selectedFaculty = val ?? 'ALL';
                    _selectedProgramme = 'ALL';
                  });
                },
              ),
              const SizedBox(width: 8),
              AdminTableDropdownFilter(
                label: 'Programme',
                icon: Icons.school_outlined,
                value: _selectedProgramme,
                items: [
                  const DropdownMenuItem(value: 'ALL', child: Text('Programme: All')),
                  ...() {
                    // Dynamic: show all faculties when ALL, or just the selected faculty's programmes
                    final seen = <String>{};
                    final items = <DropdownMenuItem<String>>[];
                    final facList = _selectedFaculty == 'ALL'
                        ? AcademicDirectory.faculties
                        : AcademicDirectory.faculties
                            .where((f) => f['code'] == _selectedFaculty)
                            .toList();
                    for (final fac in facList) {
                      final codes = (fac['programme_codes'] as Map<String, dynamic>?) ?? {};
                      for (final entry in codes.entries) {
                        final code = entry.key;
                        if (seen.contains(code)) continue;
                        seen.add(code);
                        final fullName = entry.value.toString();
                        // Strip degree prefixes for a readable short label
                        final shortLabel = fullName
                            .replaceAll('Bachelor of Computer Science (Honours) in ', '')
                            .replaceAll('Bachelor of Science (Honours) in ', '')
                            .replaceAll('Bachelor of Information Technology (Honours) in ', '')
                            .replaceAll('Bachelor of (Honours) in ', '')
                            .replaceAll('Bachelor of Science in ', '')
                            .replaceAll('Bachelor of ', '')
                            .replaceAll('Diploma in ', '')
                            .replaceAll('Foundation in ', '')
                            .replaceAll('(Honours)', '(Hons)')
                            .trim();
                        items.add(DropdownMenuItem(
                          value: code,
                          child: Text('$code - $shortLabel'),
                        ));
                      }
                    }
                    return items;
                  }(),
                ],
                onChanged: (val) {
                  setState(() => _selectedProgramme = val ?? 'ALL');
                },
              ),
              const SizedBox(width: 8),
              AdminTableDropdownFilter(
                label: 'Status',
                icon: Icons.fiber_manual_record_rounded,
                value: _selectedStatus,
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('Status: All')),
                  DropdownMenuItem(value: 'ELIGIBLE', child: Text('Status: Eligible')),
                  DropdownMenuItem(value: 'REGISTERED', child: Text('Status: Active / Registered')),
                  DropdownMenuItem(value: 'DISABLED', child: Text('Status: Disabled')),
                ],
                onChanged: (val) {
                  setState(() => _selectedStatus = val ?? 'ALL');
                  _loadDirectory();
                },
              ),
            ],
            columns: const [
              AdminTableColumn(title: 'Student ID /\nStaff ID', fixedWidth: 130, showSort: true),
              AdminTableColumn(title: 'Identity', flex: 3, showSort: true),
              AdminTableColumn(title: 'Role', flex: 1, showSort: true),
              AdminTableColumn(title: 'Faculty / Programme or Department', flex: 2, showSort: true),
              AdminTableColumn(title: 'Status', flex: 1, alignment: Alignment.centerLeft, showSort: true),
              AdminTableColumn(title: 'Actions', fixedWidth: 120, alignment: Alignment.centerLeft, showSort: false),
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
              final sorted = List<Map<String, dynamic>>.from(filteredEntries);
              sorted.sort((a, b) {
                int cmp = 0;
                switch (_sortColumn.toLowerCase()) {
                  case 'student id /\nstaff id':
                  case 'student id / staff id':
                  case 'institutional id':
                    final idA = (a['institutional_id'] ?? '').toString();
                    final idB = (b['institutional_id'] ?? '').toString();
                    final numA = int.tryParse(idA.replaceAll(RegExp(r'\D'), ''));
                    final numB = int.tryParse(idB.replaceAll(RegExp(r'\D'), ''));
                    if (numA != null && numB != null && numA != numB) {
                      cmp = numA.compareTo(numB);
                    } else {
                      cmp = idA.toLowerCase().compareTo(idB.toLowerCase());
                    }
                    break;
                  case 'identity':
                  case 'full name':
                    cmp = (a['full_name'] ?? '').toString().toLowerCase().compareTo((b['full_name'] ?? '').toString().toLowerCase());
                    break;
                  case 'email':
                    cmp = (a['email'] ?? '').toString().toLowerCase().compareTo((b['email'] ?? '').toString().toLowerCase());
                    break;
                  case 'role':
                    cmp = (a['role_name'] ?? '').toString().toLowerCase().compareTo((b['role_name'] ?? '').toString().toLowerCase());
                    break;
                  case 'faculty / programme or department':
                  case 'faculty / programme':
                    final progA = (a['program'] ?? a['department'] ?? '').toString().toLowerCase();
                    final progB = (b['program'] ?? b['department'] ?? '').toString().toLowerCase();
                    cmp = progA.compareTo(progB);
                    break;
                  case 'status':
                  default:
                    cmp = (a['status'] ?? '').toString().toLowerCase().compareTo((b['status'] ?? '').toString().toLowerCase());
                    break;
                }
                return _sortAscending ? cmp : -cmp;
              });
              return sorted;
            }(),
            rowBuilder: (entry, index) {
              final status = entry['status'] ?? 'ELIGIBLE';
              final role = entry['role_name'] ?? 'STUDENT';
              final isRegistered = status == 'REGISTERED' || status == 'LINKED';
              final isEligible = status == 'ELIGIBLE';
              final progOrDept = (entry['program'] ?? entry['department']) ?? 'General Faculty';

              final facultyAbbr = formatFacultyAbbr(entry['faculty'] ?? entry['faculty_code']);

              final cleanFullName = NameFormatter.stripAcademicTitle(entry['full_name']?.toString());

              return [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    entry['institutional_id'] ?? '—',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: const Color(0xFFEFF6FF),
                      child: Text(
                        (cleanFullName.isNotEmpty ? cleanFullName[0] : 'U').toUpperCase(),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            cleanFullName.isNotEmpty ? cleanFullName : '—',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: Color(0xFF0F172A),
                              height: 1.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                          const SizedBox(height: 3),
                          Tooltip(
                            message: '${entry['email'] ?? '—'} (Click to copy)',
                            child: InkWell(
                              onTap: () {
                                final email = entry['email']?.toString() ?? '';
                                if (email.isNotEmpty) {
                                  Clipboard.setData(ClipboardData(text: email));
                                  AdminToast.showSuccess(context, 'Email copied to clipboard');
                                }
                              },
                              borderRadius: BorderRadius.circular(4),
                              child: Text(
                                entry['email'] ?? '—',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF64748B),
                                  height: 1.2,
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                AdminStatusBadge(status: role),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      facultyAbbr,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                        letterSpacing: 0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Tooltip(
                      message: '$facultyAbbr — $progOrDept',
                      child: Text(
                        formatProgAbbr(progOrDept),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                AdminStatusBadge(status: status),
                AdminTableActions(
                  onView: () => _showViewEntryDetails(entry),
                  onEdit: () => _showEditEntryDetails(entry),
                  onToggleActive: () => _showToggleStatusDialog(entry),
                  isCurrentlyActive: isEligible || isRegistered,
                  status: status,
                  activateTooltip: 'Enable Eligibility',
                  deactivateTooltip: 'Disable Eligibility',
                ),
              ];
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String count, IconData icon, Color color) {
    return Expanded(
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
                    const SizedBox(height: 2),
                    Text(count, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
