import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/utils/name_formatter.dart';
import '../../../providers/profile_provider.dart';
import '../../../utils/phone_utils.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/my_phone_input_field.dart';
import '../../../core/constants/academic_directory.dart';
import 'admin_toast.dart';

/// Enhanced Admin Edit Account Modal
/// Supports role-conditional academic fields with cascading dropdowns.
/// STUDENT: Student ID (read-only), Email (read-only), Full Name, Phone,
///          Campus, Faculty, Programme, Year of Study, Role, Status
/// LECTURER: Title, Full Name, Staff ID (read-only), Email (read-only),
///           Phone, Campus, Faculty, Department, Office Location, Status
/// ADMIN: Full Name, Email (read-only), Phone, Department, Role, Status
class AdminEditAccountModal extends StatefulWidget {
  final Map<String, dynamic> user;
  final VoidCallback? onUserUpdated;

  const AdminEditAccountModal({
    super.key,
    required this.user,
    this.onUserUpdated,
  });

  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> user,
    VoidCallback? onUserUpdated,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AdminEditAccountModal(
        user: user,
        onUserUpdated: onUserUpdated,
      ),
    );
  }

  @override
  State<AdminEditAccountModal> createState() => _AdminEditAccountModalState();
}

class _AdminEditAccountModalState extends State<AdminEditAccountModal> {
  late final TextEditingController _fullNameCtrl;
  late final TextEditingController _phoneCtrl; // stores national part only (digits after +60)
  late final TextEditingController _officeLocationCtrl;
  late final TextEditingController _adminDepartmentCtrl;
  late String _role;
  late String _status;
  late String? _selectedCampus;
  late String? _selectedFaculty;
  late String? _selectedProgramme;
  late String? _selectedDepartment;
  late int? _yearOfStudy;
  bool _isSaving = false;
  String? _phoneError;

  static const _inputDecoration = InputDecoration(
    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: Color(0xFFCBD5E1)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: Color(0xFFCBD5E1)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: Color(0xFF2563EB), width: 1.5),
    ),
    filled: true,
    fillColor: Colors.white,
  );

  static const _readOnlyDecoration = InputDecoration(
    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: Color(0xFFE2E8F0)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: Color(0xFFE2E8F0)),
    ),
    filled: true,
    fillColor: Color(0xFFF8FAFC),
    suffixIcon: Icon(Icons.lock_outline_rounded, size: 16, color: Color(0xFF94A3B8)),
  );

  static const _labelStyle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    color: Color(0xFF334155),
  );

  @override
  void initState() {
    super.initState();
    final u = widget.user;
    final rawName = u['full_name']?.toString() ?? '';
    _fullNameCtrl = TextEditingController(text: NameFormatter.stripAcademicTitle(rawName));
    // Extract national part for MyPhoneInputField (strips +60 prefix)
    final rawPhone = u['phone_number'] ?? u['phone'] ?? '';
    _phoneCtrl = TextEditingController(
      text: rawPhone.isNotEmpty ? extractNationalPart(normalizeMalaysianPhone(rawPhone)) : '',
    );
    _officeLocationCtrl = TextEditingController(text: u['office_location'] ?? '');
    _adminDepartmentCtrl = TextEditingController(text: u['department'] ?? '');
    _role = u['role_name'] ?? 'STUDENT';
    _status = u['status'] ?? 'ACTIVE';

    _selectedCampus = _resolveFirstValid(u['campus'], AcademicDirectory.campuses)
        ?? AcademicDirectory.campuses.first;
    _selectedFaculty = AcademicDirectory.resolveCanonicalFacultyName(u['faculty']?.toString())
        ?? AcademicDirectory.faculties.first['name'] as String;

    _selectedProgramme = AcademicDirectory.resolveCanonicalProgrammeName(
      u['program']?.toString(),
      facultyName: _selectedFaculty,
      campus: _selectedCampus,
    );
    _selectedDepartment = AcademicDirectory.resolveCanonicalDepartmentName(
      u['department']?.toString(),
      facultyName: _selectedFaculty,
    );

    final rawYear = u['year_of_study'];
    _yearOfStudy = rawYear != null ? int.tryParse(rawYear.toString()) : null;
  }

  String? _resolveFirstValid(String? current, List<String> validList) {
    if (current != null && validList.contains(current)) return current;
    return null;
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _phoneCtrl.dispose();
    _officeLocationCtrl.dispose();
    _adminDepartmentCtrl.dispose();
    super.dispose();
  }

  List<String> get _facultyNames =>
      AcademicDirectory.faculties.map((f) => f['name'] as String).toList();

  List<String> get _programmesForFaculty =>
      AcademicDirectory.getProgrammesForFaculty(_selectedFaculty, campus: _selectedCampus);

  List<String> get _departmentsForFaculty =>
      AcademicDirectory.getDepartmentsForFaculty(_selectedFaculty);

  String get _effectiveRole => _role.toUpperCase();

  Future<void> _saveChanges() async {
    if (_fullNameCtrl.text.trim().isEmpty) {
      AdminToast.showError(context, 'Full Name is required.');
      return;
    }

    // Validate phone if provided
    final nationalPart = _phoneCtrl.text.trim();
    String? normalizedPhone;
    if (nationalPart.isNotEmpty) {
      normalizedPhone = normalizeMalaysianPhone(nationalPart);
      if (!isValidMalaysianPhone(normalizedPhone)) {
        setState(() => _phoneError = 'Enter valid MY number (e.g. 128889999)');
        return;
      }
    }

    final userId = widget.user['id'] is int
        ? widget.user['id']
        : int.tryParse(widget.user['id'].toString()) ?? 0;

    setState(() => _isSaving = true);
    final profileProv = Provider.of<ProfileProvider>(context, listen: false);

    try {
      final Map<String, dynamic> payload = {
        'full_name': _fullNameCtrl.text.trim(),
        'phone_number': normalizedPhone,
        'role': _role,
        'status': _status,
      };

      if (_effectiveRole == 'STUDENT') {
        if (_selectedCampus != null) payload['campus'] = _selectedCampus;
        if (_selectedFaculty != null) payload['faculty'] = _selectedFaculty;
        if (_selectedProgramme != null) payload['program'] = _selectedProgramme;
        if (_yearOfStudy != null) payload['year_of_study'] = _yearOfStudy;
      } else if (_effectiveRole == 'LECTURER') {
        if (_selectedCampus != null) payload['campus'] = _selectedCampus;
        if (_selectedFaculty != null) payload['faculty'] = _selectedFaculty;
        if (_selectedDepartment != null) payload['department'] = _selectedDepartment;
        final loc = _officeLocationCtrl.text.trim();
        if (loc.isNotEmpty) payload['office_location'] = loc;
      } else if (_effectiveRole == 'ADMIN') {
        final dept = _adminDepartmentCtrl.text.trim();
        if (dept.isNotEmpty) payload['department'] = dept;
      }

      final success = await profileProv.adminUpdateUser(userId, payload);

      if (!mounted) return;
      Navigator.pop(context);

      if (success) {
        AdminToast.showSuccess(context, 'User account saved successfully.');
        widget.onUserUpdated?.call();
      } else {
        AdminToast.showError(context, profileProv.errorMessage ?? 'Failed to update account.');
      }
    } catch (e) {
      if (mounted) {
        AdminToast.showError(context, 'Error updating account: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ─── Shared helper builders ───────────────────────────────────────────────

  Widget _label(String text, {bool required = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text.rich(
          TextSpan(
            text: text,
            style: _labelStyle,
            children: required
                ? [const TextSpan(text: ' *', style: TextStyle(color: Color(0xFFEF4444)))]
                : [],
          ),
        ),
      );

  Widget _readOnlyField(String? value, {String hint = '—'}) => TextFormField(
        initialValue: value ?? hint,
        readOnly: true,
        style: const TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
        decoration: _readOnlyDecoration,
      );

  Widget _textField(TextEditingController ctrl, {String? hint}) => TextFormField(
        controller: ctrl,
        style: const TextStyle(fontSize: 13.5, color: Color(0xFF0F172A)),
        decoration: _inputDecoration.copyWith(hintText: hint),
      );

  Widget _gap([double h = 14]) => SizedBox(height: h);
  Widget _hgap([double w = 14]) => SizedBox(width: w);

  Widget _row(Widget left, Widget right) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Expanded(child: left), _hgap(), Expanded(child: right)],
      );

  Widget _dropdownField<T extends Object>({
    required T? value,
    required List<AppDropdownItem<T>> items,
    required void Function(T) onChanged,
    T? fallback,
  }) {
    T safeValue = fallback ?? items.first.value;
    if (value != null) {
      for (final item in items) {
        if (item.value == value) {
          safeValue = item.value;
          break;
        }
      }
    }
    return AppDropdown<T>(
      value: safeValue,
      items: items,
      height: 44,
      width: double.infinity,
      onChanged: onChanged,
    );
  }

  // ─── Role-conditional form body ───────────────────────────────────────────

  Widget _buildStudentForm() {
    final u = widget.user;
    final programmes = _programmesForFaculty;
    // Validate _selectedProgramme against available list
    if (_selectedProgramme != null && !programmes.contains(_selectedProgramme)) {
      _selectedProgramme = programmes.isNotEmpty ? programmes.first : null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Row 1: Student ID (read-only), Email (read-only)
        _row(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Student ID'),
            _readOnlyField(u['student_id']?.toString() ?? u['institutional_id']?.toString()),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('University Email'),
            _readOnlyField(u['email']?.toString()),
          ]),
        ),
        _gap(),

        // Row 2: Full Name, Phone
        _row(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Full Name', required: true),
            _textField(_fullNameCtrl, hint: 'Full legal name'),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Phone Number'),
            MyPhoneInputField(
              controller: _phoneCtrl,
              errorText: _phoneError,
              onChanged: (_) { if (_phoneError != null) setState(() => _phoneError = null); },
            ),
          ]),
        ),
        _gap(),

        // Row 3: Campus, Faculty
        _row(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Campus', required: true),
            _dropdownField<String>(
              value: _selectedCampus,
              items: AcademicDirectory.campuses
                  .map((c) => AppDropdownItem(value: c, label: c))
                  .toList(),
              fallback: AcademicDirectory.campuses.first,
              onChanged: (val) => setState(() {
                _selectedCampus = val;
                // Validate faculty & programme for new campus
                final facsBycampus = AcademicDirectory.getFacultiesForCampus(val);
                if (facsBycampus.isNotEmpty && _selectedFaculty != null) {
                  final codes = facsBycampus.map((f) => f['name'] as String).toList();
                  if (!codes.contains(_selectedFaculty)) {
                    _selectedFaculty = null;
                    _selectedProgramme = null;
                  }
                }
              }),
            ),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Faculty', required: true),
            _dropdownField<String>(
              value: _selectedFaculty,
              items: _facultyNames
                  .map((f) => AppDropdownItem(value: f, label: f))
                  .toList(),
              fallback: _facultyNames.first,
              onChanged: (val) => setState(() {
                _selectedFaculty = val;
                _selectedProgramme = null; // reset programme on faculty change
              }),
            ),
          ]),
        ),
        _gap(),

        // Row 4: Programme, Year of Study
        _row(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Programme', required: true),
            programmes.isEmpty
                ? _readOnlyField('Select a faculty first')
                : _dropdownField<String>(
                    value: _selectedProgramme,
                    items: programmes
                        .map((p) => AppDropdownItem(value: p, label: p))
                        .toList(),
                    fallback: programmes.first,
                    onChanged: (val) => setState(() => _selectedProgramme = val),
                  ),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Year of Study', required: true),
            _dropdownField<int>(
              value: _yearOfStudy,
              items: const [
                AppDropdownItem(value: 1, label: 'Year 1'),
                AppDropdownItem(value: 2, label: 'Year 2'),
                AppDropdownItem(value: 3, label: 'Year 3'),
              ],
              fallback: 1,
              onChanged: (val) => setState(() => _yearOfStudy = val),
            ),
          ]),
        ),
        _gap(),

        // Row 5: Role, Status
        _buildRoleStatusRow(),
      ],
    );
  }

  Widget _buildLecturerForm() {
    final u = widget.user;
    final departments = _departmentsForFaculty;
    if (_selectedDepartment != null && departments.isNotEmpty && !departments.contains(_selectedDepartment)) {
      _selectedDepartment = departments.first;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Row 1: Staff ID (read-only), Email (read-only) - consistent with Student form
        _row(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Staff ID'),
            _readOnlyField(u['staff_id']?.toString() ?? u['institutional_id']?.toString() ?? u['id_number']?.toString()),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('University Email'),
            _readOnlyField(u['email']?.toString()),
          ]),
        ),
        _gap(),

        // Row 2: Full Name, Phone Number
        _row(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Full Name', required: true),
            _textField(_fullNameCtrl, hint: 'Full legal name'),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Phone Number'),
            MyPhoneInputField(
              controller: _phoneCtrl,
              errorText: _phoneError,
              onChanged: (_) { if (_phoneError != null) setState(() => _phoneError = null); },
            ),
          ]),
        ),
        _gap(),

        // Row 3: Campus, Faculty
        _row(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Campus', required: true),
            _dropdownField<String>(
              value: _selectedCampus,
              items: AcademicDirectory.campuses
                  .map((c) => AppDropdownItem(value: c, label: c))
                  .toList(),
              fallback: AcademicDirectory.campuses.first,
              onChanged: (val) => setState(() {
                _selectedCampus = val;
                _selectedDepartment = null;
              }),
            ),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Faculty', required: true),
            _dropdownField<String>(
              value: _selectedFaculty,
              items: _facultyNames
                  .map((f) => AppDropdownItem(value: f, label: f))
                  .toList(),
              fallback: _facultyNames.first,
              onChanged: (val) => setState(() {
                _selectedFaculty = val;
                _selectedDepartment = null;
              }),
            ),
          ]),
        ),
        _gap(),

        // Row 4: Department, Office Location
        _row(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Department', required: true),
            departments.isEmpty
                ? _readOnlyField('Select a faculty first')
                : _dropdownField<String>(
                    value: _selectedDepartment,
                    items: departments
                        .map((d) => AppDropdownItem(value: d, label: d))
                        .toList(),
                    fallback: departments.first,
                    onChanged: (val) => setState(() => _selectedDepartment = val),
                  ),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Office Location'),
            _textField(_officeLocationCtrl, hint: 'e.g. Block A, Level 3'),
          ]),
        ),
        _gap(),

        // Row 5: Role, Status
        _buildRoleStatusRow(),
      ],
    );
  }

  Widget _buildAdminForm() {
    final u = widget.user;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Row 1: Full Name, Email (read-only)
        _row(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Full Name', required: true),
            _textField(_fullNameCtrl, hint: 'Full legal name'),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('University Email'),
            _readOnlyField(u['email']?.toString()),
          ]),
        ),
        _gap(),

        // Row 2: Phone, Department
        _row(
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Phone Number'),
            MyPhoneInputField(
              controller: _phoneCtrl,
              errorText: _phoneError,
              onChanged: (_) { if (_phoneError != null) setState(() => _phoneError = null); },
            ),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _label('Department'),
            _textField(_adminDepartmentCtrl, hint: 'e.g. IT Department'),
          ]),
        ),
        _gap(),

        // Row 3: Role, Status
        _buildRoleStatusRow(),
      ],
    );
  }

  Widget _buildRoleStatusRow() => _row(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _label('System Role', required: true),
          _dropdownField<String>(
            value: _role,
            items: const [
              AppDropdownItem(value: 'STUDENT', label: 'Student'),
              AppDropdownItem(value: 'LECTURER', label: 'Lecturer'),
              AppDropdownItem(value: 'ADMIN', label: 'Administrator'),
            ],
            fallback: 'STUDENT',
            onChanged: (val) => setState(() => _role = val),
          ),
        ]),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _label('Account Status', required: true),
          _buildStatusDropdown(),
        ]),
      );

  Widget _buildStatusDropdown() => _dropdownField<String>(
        value: _status,
        items: const [
          AppDropdownItem(value: 'ACTIVE', label: 'Active'),
          AppDropdownItem(value: 'INVITED', label: 'Invited'),
          AppDropdownItem(value: 'PENDING_APPROVAL', label: 'Pending Approval'),
          AppDropdownItem(value: 'INACTIVE', label: 'Inactive'),
        ],
        fallback: 'ACTIVE',
        onChanged: (val) => setState(() => _status = val),
      );

  @override
  Widget build(BuildContext context) {
    final effectiveRole = _effectiveRole;
    final title = effectiveRole == 'LECTURER'
        ? 'Edit Lecturer Account'
        : effectiveRole == 'ADMIN'
            ? 'Edit Admin Account'
            : 'Edit Student Account';
    final subtitle = effectiveRole == 'LECTURER'
        ? 'Update lecturer profile, academic department, and account status.'
        : effectiveRole == 'ADMIN'
            ? 'Update administrator name, contact and account status.'
            : 'Update student profile, academic programme, and account status.';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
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
                // ── Header ──────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 14, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: const Icon(Icons.edit_note_rounded,
                            color: Color(0xFFD97706), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0F172A))),
                            const SizedBox(height: 2),
                            Text(subtitle,
                                style: const TextStyle(
                                    fontSize: 12.5, color: Color(0xFF64748B))),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded,
                            size: 20, color: Color(0xFF94A3B8)),
                        tooltip: 'Close',
                        splashRadius: 18,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),

                // ── Scrollable Form Body ─────────────────────────────
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.65,
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: effectiveRole == 'LECTURER'
                        ? _buildLecturerForm()
                        : effectiveRole == 'ADMIN'
                            ? _buildAdminForm()
                            : _buildStudentForm(),
                  ),
                ),

                // ── Read-only note ───────────────────────────────────
                Container(
                  margin: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.lock_outline_rounded, size: 13, color: Color(0xFF64748B)),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Fields marked with 🔒 are read-only. '
                          'ID and email can only be changed through secure admin workflows.',
                          style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),

                // ── Footer Actions ────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF475569),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 11),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text('Cancel',
                            style: TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13)),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: _isSaving ? null : _saveChanges,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 22, vertical: 11),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Text('Save Changes',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13)),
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
}
