import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/name_formatter.dart';
import '../../models/consultation_models.dart';
import '../../models/profile_models.dart';
import '../../providers/attendance_waitlist_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_time_wheel_picker.dart';

class JoinWaitlistDialog extends StatefulWidget {
  final LecturerDiscoveryModel lecturer;
  final DateTime? initialDate;
  final int? initialCategoryId;

  const JoinWaitlistDialog({
    super.key,
    required this.lecturer,
    this.initialDate,
    this.initialCategoryId,
  });

  @override
  State<JoinWaitlistDialog> createState() => _JoinWaitlistDialogState();
}

class _JoinWaitlistDialogState extends State<JoinWaitlistDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();

  DateTime? _selectedDate;
  TimeOfDay _startTime = const TimeOfDay(hour: 10, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 11, minute: 0);
  int? _selectedCategoryId;

  List<CategoryModel> _getRelevantCategories(List<CategoryModel> allCategories) {
    if (allCategories.isEmpty) return [];
    final lecCatIds = widget.lecturer.expertise.map((e) => e.categoryId).where((id) => id > 0).toSet();
    final lecFacultyCodes = <String>{};
    for (final cat in allCategories) {
      if (lecCatIds.contains(cat.id) &&
          cat.facultyCode != null &&
          cat.facultyCode!.isNotEmpty &&
          cat.facultyCode!.toUpperCase() != 'GENERAL') {
        lecFacultyCodes.add(cat.facultyCode!.toUpperCase());
      }
    }
    if (lecCatIds.isEmpty && lecFacultyCodes.isEmpty) return allCategories;
    final filtered = allCategories.where((cat) {
      final fc = (cat.facultyCode ?? '').toUpperCase();
      return lecCatIds.contains(cat.id) || lecFacultyCodes.contains(fc) || fc == 'GENERAL';
    }).toList();
    return filtered.isNotEmpty ? filtered : allCategories;
  }

  void _adjustTimeForDate(DateTime date) {
    final now = DateTime.now();
    final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
    if (!isToday) return;

    final nowMinutes = now.hour * 60 + now.minute;
    final startMinutes = _startTime.hour * 60 + _startTime.minute;
    if (startMinutes <= nowMinutes) {
      // Round up to next 15-min interval + 15 mins buffer (clamped to 23:00 max)
      final nextStart = (((nowMinutes + 15) ~/ 15) * 15).clamp(0, 23 * 60);
      final nextEnd = (nextStart + 60).clamp(nextStart + 15, 23 * 60 + 55);
      _startTime = TimeOfDay(hour: nextStart ~/ 60, minute: nextStart % 60);
      _endTime = TimeOfDay(hour: nextEnd ~/ 60, minute: nextEnd % 60);
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now().add(const Duration(days: 1));
    _adjustTimeForDate(_selectedDate!);
    _selectedCategoryId = widget.initialCategoryId;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
      if (profileProvider.categories.isEmpty) {
        await profileProvider.fetchCategories();
      }
      if (!mounted) return;
      final relevant = _getRelevantCategories(profileProvider.categories);
      if (_selectedCategoryId == null && relevant.isNotEmpty) {
        setState(() {
          _selectedCategoryId = relevant.first.id;
        });
      }
    });
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  String _formatTimeOfDay(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m:00';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a preferred date'), backgroundColor: AppColors.warning),
      );
      return;
    }

    final startMinutes = _startTime.hour * 60 + _startTime.minute;
    final endMinutes = _endTime.hour * 60 + _endTime.minute;
    if (endMinutes <= startMinutes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End time must be strictly after start time'), backgroundColor: AppColors.warning),
      );
      return;
    }

    final now = DateTime.now();
    final selectedStartDt = DateTime(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
      _startTime.hour,
      _startTime.minute,
    );
    if (!selectedStartDt.isAfter(now)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a future start time for today.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final provider = Provider.of<AttendanceWaitlistProvider>(context, listen: false);
    final ok = await provider.joinWaitingList({
      'lecturer_profile_id': widget.lecturer.id,
      'preferred_date': DateFormat('yyyy-MM-dd').format(_selectedDate!),
      'preferred_time_start': _formatTimeOfDay(_startTime),
      'preferred_time_end': _formatTimeOfDay(_endTime),
      'category_id': _selectedCategoryId,
      'reason': _reasonController.text.trim(),
    });

    if (mounted) {
      if (ok) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Joined waiting list! You will be notified if a slot opens up.'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(provider.errorMessage ?? 'Failed to join waiting list'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AttendanceWaitlistProvider>(context);
    final profileProvider = Provider.of<ProfileProvider>(context);
    final categories = _getRelevantCategories(profileProvider.categories);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.all(24),
        constraints: const BoxConstraints(maxWidth: 500),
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
                        color: AppColors.warning.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.queue, color: AppColors.warning),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Join Waiting List Queue', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                          Text('Get notified when a slot opens with ${NameFormatter.formatLecturerName(title: widget.lecturer.title, fullName: widget.lecturer.fullName)}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                  ],
                ),
                const Divider(height: 20),

                // Preferred Date Picker
                const Text('Preferred Date:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                InkWell(
                  onTap: () async {
                    final now = DateTime.now();
                    final today = DateTime(now.year, now.month, now.day);
                    final initial = (_selectedDate != null && !_selectedDate!.isBefore(today))
                        ? _selectedDate!
                        : today;
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: initial,
                      firstDate: today,
                      lastDate: today.add(const Duration(days: 60)),
                    );
                    if (picked != null) {
                      setState(() {
                        _selectedDate = picked;
                        _adjustTimeForDate(picked);
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.cardBorder),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_month, size: 18, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(
                          _selectedDate != null
                              ? DateFormat('EEEE, d MMM yyyy').format(_selectedDate!)
                              : 'Select Date',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        const Text('Change', style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Time Range Row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('From Time:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          const SizedBox(height: 4),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showAppTimeWheelPicker(
                                context: context,
                                initialTime: _startTime,
                                title: 'From Time',
                                minuteInterval: 5,
                              );
                              if (picked != null) setState(() => _startTime = picked);
                            },
                            icon: const Icon(Icons.schedule, size: 16),
                            label: Text(
                              '${_startTime.hour.toString().padLeft(2, '0')}:${_startTime.minute.toString().padLeft(2, '0')}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('To Time:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          const SizedBox(height: 4),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showAppTimeWheelPicker(
                                context: context,
                                initialTime: _endTime,
                                title: 'To Time',
                                minuteInterval: 5,
                              );
                              if (picked != null) setState(() => _endTime = picked);
                            },
                            icon: const Icon(Icons.schedule, size: 16),
                            label: Text(
                              '${_endTime.hour.toString().padLeft(2, '0')}:${_endTime.minute.toString().padLeft(2, '0')}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Category
                const Text('Category / Topic:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                AppDropdownFormField<int>(
                  initialValue: _selectedCategoryId,
                  hintText: 'Select Consultation Category',
                  items: categories.map((c) {
                    return AppDropdownItem<int>(
                      value: c.id,
                      label: c.name,
                    );
                  }).toList(),
                  onSelectionChanged: (val) => setState(() => _selectedCategoryId = val),
                  validator: (v) => v == null ? 'Please select a category' : null,
                ),
                const SizedBox(height: 14),

                // Reason
                TextFormField(
                  controller: _reasonController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Consultation Goal / Urgent Reason',
                    hintText: 'Briefly state why you need this consultation slot urgently...',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Please enter a consultation reason' : null,
                ),
                const SizedBox(height: 20),

                // Submit Button
                ElevatedButton.icon(
                  onPressed: provider.isLoading ? null : _submit,
                  icon: const Icon(Icons.queue),
                  label: provider.isLoading
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Confirm & Join Queue'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
