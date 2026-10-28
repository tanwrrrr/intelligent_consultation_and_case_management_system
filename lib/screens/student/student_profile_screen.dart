import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';

class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({super.key});

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _facultyController = TextEditingController();
  final _programController = TextEditingController();
  final _interestsController = TextEditingController();
  int _yearOfStudy = 1;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadProfile();
    });
  }

  Future<void> _loadProfile() async {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    await profileProvider.fetchStudentProfile();
    final profile = profileProvider.studentProfile;
    if (profile != null) {
      _nameController.text = profile.fullName;
      _phoneController.text = profile.phoneNumber ?? '';
      _facultyController.text = profile.faculty;
      _programController.text = profile.program;
      _yearOfStudy = profile.yearOfStudy;
      _interestsController.text = profile.academicInterests ?? '';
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
    _interestsController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);

    final success = await profileProvider.updateStudentProfile({
      'full_name': _nameController.text.trim(),
      'phone_number': _phoneController.text.trim(),
      'faculty': _facultyController.text.trim(),
      'program': _programController.text.trim(),
      'year_of_study': _yearOfStudy,
      'academic_interests': _interestsController.text.trim(),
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
  Widget build(BuildContext context) {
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
                                          'Student ID: ${profile?.studentIdNumber ?? 'STU-2023-0101'}',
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
                                TextFormField(
                                  controller: _phoneController,
                                  decoration: const InputDecoration(labelText: 'Phone Number', prefixIcon: Icon(Icons.phone_outlined)),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _facultyController,
                                  decoration: const InputDecoration(labelText: 'Faculty', prefixIcon: Icon(Icons.account_balance_outlined)),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _programController,
                                  decoration: const InputDecoration(labelText: 'Degree / Program', prefixIcon: Icon(Icons.school_outlined)),
                                ),
                                const SizedBox(height: 14),
                                DropdownButtonFormField<int>(
                                  initialValue: _yearOfStudy,
                                  decoration: const InputDecoration(labelText: 'Year of Study', prefixIcon: Icon(Icons.calendar_today_outlined)),
                                  items: const [
                                    DropdownMenuItem(value: 1, child: Text('Year 1')),
                                    DropdownMenuItem(value: 2, child: Text('Year 2')),
                                    DropdownMenuItem(value: 3, child: Text('Year 3')),
                                    DropdownMenuItem(value: 4, child: Text('Year 4 / Postgrad')),
                                  ],
                                  onChanged: (val) => setState(() => _yearOfStudy = val ?? 1),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _interestsController,
                                  maxLines: 3,
                                  decoration: const InputDecoration(
                                    labelText: 'Academic Interests & Preferences',
                                    hintText: 'e.g. Software engineering, FYP topics, career guidance...',
                                  ),
                                ),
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
