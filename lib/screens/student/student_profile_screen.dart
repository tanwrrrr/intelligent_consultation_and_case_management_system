import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/my_phone_input_field.dart';
import '../../utils/phone_utils.dart';

class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({super.key});

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _facultyController = TextEditingController();
  final _programController = TextEditingController();
  int _yearOfStudy = 1;
  bool _isInitialized = false;
  String? _phoneError;

  @override
  bool get wantKeepAlive => true;

  // Selected academic interests
  final Set<String> _selectedInterests = {};

  // Standard recommended academic interest categories categorized by faculty/domain
  static const Map<String, List<String>> _interestCategories = {
    'Technology & Computing': [
      'Software Engineering',
      'Artificial Intelligence',
      'Machine Learning',
      'Cybersecurity',
      'Data Science',
      'Mobile Application Development',
      'Cloud Computing',
      'Web Development',
      'Database Systems',
      'DevOps & System Admin',
      'Internet of Things (IoT)',
    ],
    'Accountancy & Taxation': [
      'Financial Accounting (MFRS/IFRS)',
      'Corporate Taxation',
      'Personal Income Tax & SST',
      'Auditing & Assurance Services',
      'Management Accounting & Costing',
      'Financial Statement Analysis',
      'Forensic Accounting & Fraud Examination',
    ],
    'Finance & Banking': [
      'Corporate Finance',
      'Investment Analysis & Portfolio Management',
      'Financial Markets & Institutions',
      'Risk Management & Derivatives',
      'Fintech & Digital Banking',
      'Business Valuation & Mergers',
    ],
    'Business & Management': [
      'Strategic Management & Business Policy',
      'Digital Marketing & Social Media Strategy',
      'Supply Chain & Operations Management',
      'Human Resource Management',
      'Entrepreneurship & Startup Innovation',
      'International Business',
    ],
    'Engineering & Sciences': [
      'Microcontrollers & Embedded Systems',
      'Renewable Energy & Power Systems',
      'Structural Engineering',
      'Food Biotechnology & Safety',
      'Applied Mathematics & Statistics',
    ],
    'General & Guidance': [
      'Final Year Project (FYP) Mentorship',
      'Academic Advising & Course Planning',
      'Career & Industry Readiness',
      'Resume Review & Interview Preparation',
      'Research Methodology & Academic Writing',
    ],
  };

  static final List<String> _suggestedInterests = _interestCategories.values
      .expand((list) => list)
      .toList();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadProfile();
    });
  }

  static String _shortenFaculty(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final s = raw.toUpperCase();
    if (s.contains('FOCS') || s.contains('COMPUTING')) return 'FOCS';
    if (s.contains('FAFB') || s.contains('ACCOUNTANCY') || s.contains('BUSINESS')) return 'FAFB';
    if (s.contains('FOAS') || s.contains('APPLIED SCIENCE')) return 'FOAS';
    if (s.contains('FOBE') || s.contains('BUILT ENVIRONMENT')) return 'FOBE';
    if (s.contains('FEBE') || s.contains('FOET') || s.contains('ENGINEERING')) return 'FEBE';
    if (s.contains('FCCI') || s.contains('COMMUNICATION') || s.contains('CREATIVE')) return 'FCCI';
    if (s.contains('FSSH') || s.contains('SOCIAL SCIENCE')) return 'FSSH';
    return raw.trim();
  }

  static String _shortenProgram(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final s = raw.toUpperCase();
    if (s == 'RSW' || s == 'RSD' || s == 'RDS' || s == 'RIS' || s == 'RIT' || s == 'RCS' || s == 'RAC' || s == 'RST' || s == 'REI') {
      return s;
    }
    // Software Engineering -> RSW
    if (s.contains('SOFTWARE ENGINEERING') || s.contains('(RSW)')) return 'RSW';
    // Software Systems Development -> RSD
    if (s.contains('SOFTWARE SYSTEM') || s.contains('SOFTWARE SYSTEMS') || s.contains('(RSD)')) return 'RSD';
    // Data Science -> RDS
    if (s.contains('DATA SCIENCE') || s.contains('(RDS)')) return 'RDS';
    // Information Security -> RIS
    if (s.contains('SECURITY') || s.contains('(RIS)')) return 'RIS';
    // Interactive Software -> RIT
    if (s.contains('INTERACTIVE') || s.contains('INTERNET') || s.contains('(RIT)')) return 'RIT';
    // Computer Science -> RCS
    if (s.contains('COMPUTER SCIENCE') || s.contains('(RCS)')) return 'RCS';
    // Accounting -> RAC
    if (s.contains('ACCOUNT') || s.contains('(RAC)')) return 'RAC';
    return raw.trim();
  }

  Future<void> _loadProfile() async {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    await profileProvider.fetchCategories();
    await profileProvider.fetchStudentProfile();
    final profile = profileProvider.studentProfile;
    if (profile != null) {
      _nameController.text = profile.fullName;
      _phoneController.text = extractNationalPart(profile.phoneNumber ?? '');
      _facultyController.text = _shortenFaculty(profile.faculty);
      _programController.text = _shortenProgram(profile.program);
      _yearOfStudy = profile.yearOfStudy;

      _selectedInterests.clear();
      if (profile.academicInterests != null && profile.academicInterests!.trim().isNotEmpty) {
        final rawList = profile.academicInterests!.split(RegExp(r'[,;]'));
        for (var item in rawList) {
          final trimmed = item.trim();
          if (trimmed.isNotEmpty) {
            _selectedInterests.add(trimmed);
          }
        }
      }

      setState(() {
        _isInitialized = true;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _facultyController.dispose();
    _programController.dispose();
    super.dispose();
  }

  Future<void> _saveAcademicInterestsOnly() async {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    final interestsStr = _selectedInterests.join(', ');
    final success = await profileProvider.updateStudentProfile({
      'academic_interests': interestsStr,
    });
    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Academic interests updated (${_selectedInterests.length} selected)'
                : 'Failed to save academic interests',
          ),
          backgroundColor: success ? AppColors.success : AppColors.error,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _openInterestsPicker() {
    final searchCtrl = TextEditingController();
    String selectedDomain = 'All';
    final initialSnapshot = Set<String>.from(_selectedInterests);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final query = searchCtrl.text.toLowerCase().trim();

          List<String> basePool;
          if (selectedDomain == 'All') {
            basePool = <String>{..._suggestedInterests, ..._selectedInterests}.toList();
          } else {
            final domainItems = _interestCategories[selectedDomain] ?? [];
            final domainSelected = _selectedInterests.where((i) => domainItems.contains(i));
            basePool = <String>{...domainItems, ...domainSelected}.toList();
          }

          final filteredOptions = query.isEmpty
              ? basePool
              : basePool.where((opt) => opt.toLowerCase().contains(query)).toList();

          return Container(
            height: MediaQuery.of(context).size.height * 0.80,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 16,
              left: 20,
              right: 20,
              top: 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(Icons.psychology_alt_outlined, color: AppColors.primary),
                    const SizedBox(width: 8),
                    const Text('Select Academic Interests', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    if (_selectedInterests.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          setState(() => _selectedInterests.clear());
                          setModalState(() {});
                        },
                        child: const Text('Clear All', style: TextStyle(color: AppColors.error)),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: searchCtrl,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, size: 20),
                    hintText: 'Search interests (e.g. AI, Tax, Audit, Marketing)...',
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onChanged: (_) => setModalState(() {}),
                ),
                const SizedBox(height: 10),
                // Horizontal category domain filter chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: const Text('All'),
                          selected: selectedDomain == 'All',
                          selectedColor: AppColors.primary.withValues(alpha: 0.15),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: selectedDomain == 'All' ? FontWeight.bold : FontWeight.w500,
                            color: selectedDomain == 'All' ? AppColors.primary : AppColors.textSecondary,
                          ),
                          onSelected: (val) {
                            if (val) setModalState(() => selectedDomain = 'All');
                          },
                        ),
                      ),
                      ..._interestCategories.keys.map((domain) {
                        final isSel = selectedDomain == domain;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(domain),
                            selected: isSel,
                            selectedColor: AppColors.primary.withValues(alpha: 0.15),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                              color: isSel ? AppColors.primary : AppColors.textSecondary,
                            ),
                            onSelected: (val) {
                              if (val) setModalState(() => selectedDomain = domain);
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.builder(
                    itemCount: filteredOptions.length,
                    itemBuilder: (c, idx) {
                      final item = filteredOptions[idx];
                      final isSelected = _selectedInterests.contains(item);
                      return CheckboxListTile(
                        value: isSelected,
                        title: Text(item, style: TextStyle(
                          fontSize: 14,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          color: isSelected ? AppColors.primary : AppColors.textPrimary,
                        )),
                        activeColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        tileColor: isSelected ? const Color(0xFFEFF6FF) : null,
                        dense: true,
                        onChanged: (val) {
                          setState(() {
                            if (val == true) {
                              _selectedInterests.add(item);
                            } else {
                              _selectedInterests.remove(item);
                            }
                          });
                          setModalState(() {});
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(modalCtx);
                      final changed = _selectedInterests.length != initialSnapshot.length ||
                          !_selectedInterests.containsAll(initialSnapshot);
                      if (changed) {
                        _saveAcademicInterestsOnly();
                      }
                    },
                    child: Text('Done (${_selectedInterests.length} selected)'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please fix the highlighted profile fields before saving.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }

    final rawPhone = _phoneController.text.trim();
    String? normalizedPhone;
    if (rawPhone.isNotEmpty) {
      normalizedPhone = normalizeMalaysianPhone(rawPhone);
      if (!isValidMalaysianPhone(normalizedPhone)) {
        setState(() => _phoneError = 'Enter a valid Malaysian mobile number (e.g. 128889999)');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please enter a valid Malaysian mobile number before saving.'),
              backgroundColor: AppColors.error,
            ),
          );
        }
        return;
      }
    }

    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    final interestsStr = _selectedInterests.join(', ');

    final success = await profileProvider.updateStudentProfile({
      'full_name': _nameController.text.trim(),
      'phone_number': normalizedPhone ?? '',
      'faculty': _facultyController.text.trim(),
      'program': _programController.text.trim(),
      'year_of_study': _yearOfStudy,
      'academic_interests': interestsStr,
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? 'Profile updated successfully' : 'Failed to update profile'),
          backgroundColor: success ? AppColors.success : AppColors.error,
        ),
      );
    }
  }

  @override
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final profileProvider = Provider.of<ProfileProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final profile = profileProvider.studentProfile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Student Profile'),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout, color: AppColors.error),
            onPressed: () => authProvider.logout(),
          ),
        ],
      ),
      body: profileProvider.isLoading && !_isInitialized
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 650),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Profile Header Card
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 36,
                                  backgroundColor: AppColors.roleStudent.withValues(alpha: 0.2),
                                  child: const Icon(Icons.person, size: 40, color: AppColors.roleStudent),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        profile?.fullName ?? authProvider.currentUser?.fullName ?? 'Student',
                                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        profile?.email ?? authProvider.currentUser?.email ?? '',
                                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                                      ),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.roleStudent.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'Student ID: ${profile?.studentIdNumber ?? '2500001'}',
                                          style: const TextStyle(color: AppColors.roleStudent, fontSize: 12, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Form Section
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'Personal & Academic Information',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: _nameController,
                                  decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.badge_outlined)),
                                  validator: (val) => val == null || val.trim().isEmpty ? 'Full name required' : null,
                                ),
                                const SizedBox(height: 14),
                                const Text('Phone Number', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                                const SizedBox(height: 6),
                                MyPhoneInputField(
                                  controller: _phoneController,
                                  errorText: _phoneError,
                                  onChanged: (_) {
                                    if (_phoneError != null) setState(() => _phoneError = null);
                                  },
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _facultyController,
                                  readOnly: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Faculty',
                                    prefixIcon: Icon(Icons.account_balance_outlined),
                                    suffixIcon: Icon(Icons.lock_outline, size: 16, color: Color(0xFF94A3B8)),
                                    fillColor: Color(0xFFF8FAFC),
                                    filled: true,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _programController,
                                  readOnly: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Degree / Program',
                                    prefixIcon: Icon(Icons.school_outlined),
                                    suffixIcon: Icon(Icons.lock_outline, size: 16, color: Color(0xFF94A3B8)),
                                    fillColor: Color(0xFFF8FAFC),
                                    filled: true,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  initialValue: 'Year $_yearOfStudy',
                                  key: ValueKey('year_$_yearOfStudy'),
                                  readOnly: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Year of Study',
                                    prefixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                                    suffixIcon: Icon(Icons.lock_outline, size: 16, color: Color(0xFF94A3B8)),
                                    fillColor: Color(0xFFF8FAFC),
                                    filled: true,
                                  ),
                                ),
                                const SizedBox(height: 24),

                                // ─── ACADEMIC INTERESTS SECTION (COMPACT MULTI-SELECT) ─────
                                Row(
                                  children: [
                                    const Icon(Icons.psychology_alt_outlined, size: 20, color: Color(0xFF2563EB)),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'Academic Interests',
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                    ),
                                    const Spacer(),
                                    Text(
                                      'Optional',
                                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Select subjects you are interested in to help personalize lecturer recommendations.',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                ),
                                const SizedBox(height: 10),

                                // Collapsed Dropdown Selector
                                InkWell(
                                  onTap: _openInterestsPicker,
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: const Color(0xFFCBD5E1)),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.interests_outlined, size: 20, color: AppColors.primary),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            _selectedInterests.isEmpty
                                                ? 'Tap to select academic interests...'
                                                : '${_selectedInterests.length} interest${_selectedInterests.length > 1 ? 's' : ''} selected',
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: _selectedInterests.isEmpty ? AppColors.textMuted : AppColors.textPrimary,
                                              fontWeight: _selectedInterests.isEmpty ? FontWeight.normal : FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const Icon(Icons.arrow_drop_down, color: AppColors.textSecondary),
                                      ],
                                    ),
                                  ),
                                ),
                                if (_selectedInterests.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: _selectedInterests.map((interest) {
                                      return InputChip(
                                        label: Text(
                                          interest,
                                          style: const TextStyle(fontSize: 12, color: Color(0xFF1E40AF)),
                                        ),
                                        backgroundColor: const Color(0xFFEFF6FF),
                                        side: const BorderSide(color: Color(0xFFBFDBFE)),
                                        deleteIconColor: const Color(0xFF2563EB),
                                        onDeleted: () {
                                          setState(() => _selectedInterests.remove(interest));
                                          _saveAcademicInterestsOnly();
                                        },
                                      );
                                    }).toList(),
                                  ),
                                ],

                                const SizedBox(height: 24),

                                ElevatedButton.icon(
                                  onPressed: profileProvider.isLoading ? null : _saveProfile,
                                  icon: const Icon(Icons.save_outlined),
                                  label: profileProvider.isLoading
                                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                      : const Text('Save Profile Changes'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
