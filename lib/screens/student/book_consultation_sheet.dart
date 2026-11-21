import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/name_formatter.dart';
import '../../models/consultation_models.dart';
import '../../models/profile_models.dart';
import '../../providers/consultation_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_dropdown.dart';
import 'join_waitlist_dialog.dart';

class BookConsultationSheet extends StatefulWidget {
  final LecturerDiscoveryModel lecturer;
  final DateTime? initialDate;
  final String? initialTimeRange; // ANY, MORNING, AFTERNOON
  final String? initialFacultyCode;
  final int? initialCategoryId;
  final String? initialCategoryName;
  final String? initialTopic;

  const BookConsultationSheet({
    super.key,
    required this.lecturer,
    this.initialDate,
    this.initialTimeRange,
    this.initialFacultyCode,
    this.initialCategoryId,
    this.initialCategoryName,
    this.initialTopic,
  });

  @override
  State<BookConsultationSheet> createState() => _BookConsultationSheetState();
}

class _BookConsultationSheetState extends State<BookConsultationSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  bool _dateLockedFromMatch = false;
  bool _applyTimeWindowFilter = false;
  ConsultationSlotModel? _selectedSlot;
  int? _selectedCategoryId;
  String _mode = 'PHYSICAL'; // PHYSICAL, ONLINE
  bool _isLoadingSlots = true;
  bool _formSubmitted = false;
  String? _slotError;

  // Cache of all future slots for this lecturer to enable instant date switching & auto-selection
  List<ConsultationSlotModel> _allFutureSlots = [];
  Set<String> _availableDatesSet = {};

  @override
  void initState() {
    super.initState();
    // Preserve Preferred Date & Time Window chosen on Recommendation Screen
    if (widget.initialDate != null) {
      _selectedDate = widget.initialDate!;
      _dateLockedFromMatch = true;
    }
    if (widget.initialTimeRange == 'MORNING' || widget.initialTimeRange == 'AFTERNOON') {
      _applyTimeWindowFilter = true;
    }

    // Prefill topic if provided
    if (widget.initialTopic != null && widget.initialTopic!.trim().isNotEmpty) {
      _titleController.text = widget.initialTopic!.trim();
    }

    // Set initial category if provided
    if (widget.initialCategoryId != null && widget.initialCategoryId! > 0) {
      _selectedCategoryId = widget.initialCategoryId;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initAvailability();
      final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
      if (profileProvider.categories.isEmpty) {
        profileProvider.fetchCategories();
      }
    });
  }

  /// Fetches all future slots for the lecturer.
  /// If a preferred date was passed from Smart Recommendation, keeps that exact date selected;
  /// otherwise auto-selects the nearest date with open slots.
  Future<void> _initAvailability() async {
    setState(() => _isLoadingSlots = true);
    final consultationProvider = Provider.of<ConsultationProvider>(context, listen: false);

    // Fetch all future slots without date constraint
    await consultationProvider.fetchLecturerSlots(widget.lecturer.id);
    final slots = consultationProvider.lecturerSlots;

    if (!mounted) return;

    if (slots.isNotEmpty) {
      // Find valid dates (today or in future)
      final nowStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final validSlots = slots.where((s) => s.slotDate.compareTo(nowStr) >= 0 && s.isAvailable).toList();

      if (validSlots.isNotEmpty) {
        final earliestDateStr = validSlots.first.slotDate;
        final parsedDate = DateTime.tryParse(earliestDateStr) ?? DateTime.now();

        setState(() {
          _allFutureSlots = validSlots;
          _availableDatesSet = validSlots.map((s) => s.slotDate).toSet();
          // Preserve user's Preferred Date from Match screen if provided!
          if (widget.initialDate == null) {
            _selectedDate = parsedDate;
          }
          _isLoadingSlots = false;
          _selectedSlot = null;
        });
        return;
      }
    }

    setState(() {
      _allFutureSlots = [];
      _availableDatesSet = {};
      _isLoadingSlots = false;
      _selectedSlot = null;
    });
  }

  /// Reloads slots for the currently selected date
  Future<void> _loadSlotsForSelectedDate() async {
    setState(() {
      _isLoadingSlots = true;
      _selectedSlot = null;
      _slotError = null;
    });

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final consultationProvider = Provider.of<ConsultationProvider>(context, listen: false);
    await consultationProvider.fetchLecturerSlots(widget.lecturer.id, date: dateStr);

    if (!mounted) return;
    setState(() {
      _isLoadingSlots = false;
    });
  }

  List<ConsultationSlotModel> _getSlotsForDate(DateTime date, {bool applyTimeFilter = true}) {
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    // Filter strictly to the selected date! Never fall back to slots from a different date.
    final cachedForDate = _allFutureSlots.where((s) => s.slotDate == dateStr && s.isAvailable).toList();
    List<ConsultationSlotModel> daySlots;
    if (cachedForDate.isNotEmpty) {
      daySlots = cachedForDate;
    } else {
      final providerSlots = Provider.of<ConsultationProvider>(context, listen: false).lecturerSlots;
      daySlots = providerSlots.where((s) => s.slotDate == dateStr && s.isAvailable).toList();
    }

    if (applyTimeFilter && _applyTimeWindowFilter) {
      if (widget.initialTimeRange == 'MORNING') {
        return daySlots.where((s) => s.startMinutes < 12 * 60).toList();
      } else if (widget.initialTimeRange == 'AFTERNOON') {
        return daySlots.where((s) => s.startMinutes >= 12 * 60).toList();
      }
    }
    return daySlots;
  }

  /// Filters university categories to only those relevant to this lecturer
  /// (lecturer's expertise categories, their faculty, and GENERAL categories).
  List<CategoryModel> _getRelevantCategories(List<CategoryModel> allCategories) {
    if (allCategories.isEmpty) return [];

    final lecCatIds = widget.lecturer.expertise.map((e) => e.categoryId).where((id) => id > 0).toSet();
    final lecFacultyCodes = <String>{};

    if (widget.initialFacultyCode != null &&
        widget.initialFacultyCode!.isNotEmpty &&
        widget.initialFacultyCode!.toUpperCase() != 'ALL') {
      lecFacultyCodes.add(widget.initialFacultyCode!.toUpperCase());
    }

    for (final cat in allCategories) {
      if (lecCatIds.contains(cat.id) &&
          cat.facultyCode != null &&
          cat.facultyCode!.isNotEmpty &&
          cat.facultyCode!.toUpperCase() != 'GENERAL') {
        lecFacultyCodes.add(cat.facultyCode!.toUpperCase());
      }
    }

    if (lecCatIds.isEmpty && lecFacultyCodes.isEmpty) {
      return allCategories;
    }

    final filtered = allCategories.where((cat) {
      final fc = (cat.facultyCode ?? '').toUpperCase();
      return lecCatIds.contains(cat.id) || lecFacultyCodes.contains(fc) || fc == 'GENERAL';
    }).toList();

    return filtered.isNotEmpty ? filtered : allCategories;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submitBooking() async {
    setState(() => _formSubmitted = true);
    final formValid = _formKey.currentState!.validate();

    if (_selectedSlot == null) {
      setState(() => _slotError = 'Please select an available time slot.');
    } else {
      setState(() => _slotError = null);
    }

    if (!formValid || _selectedSlot == null) return;

    final consultationProvider = Provider.of<ConsultationProvider>(context, listen: false);
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);

    final success = await consultationProvider.bookConsultation({
      'lecturer_profile_id': widget.lecturer.id,
      'slot_id': _selectedSlot!.id,
      'consultation_date': dateStr,
      'start_time': _selectedSlot!.startTime,
      'end_time': _selectedSlot!.endTime,
      'category_id': _selectedCategoryId,
      'title': _titleController.text.trim(),
      'description': _descriptionController.text.trim(),
      'mode': _mode,
    });

    if (mounted) {
      if (success) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Consultation request submitted! Awaiting lecturer approval.'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(consultationProvider.errorMessage ?? 'Booking failed due to schedule conflict.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = Provider.of<ProfileProvider>(context);
    final consultationProvider = Provider.of<ConsultationProvider>(context);
    final currentSlots = _getSlotsForDate(_selectedDate);
    final allDaySlots = _getSlotsForDate(_selectedDate, applyTimeFilter: false);
    final relevantCategories = _getRelevantCategories(profileProvider.categories);
    final hasCategoryPrefilled = widget.initialCategoryId != null && widget.initialCategoryId! > 0;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: 24,
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        autovalidateMode: _formSubmitted ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header & Lecturer Info
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.roleLecturer.withValues(alpha: 0.15),
                    child: const Icon(Icons.person, color: AppColors.roleLecturer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Book with ${NameFormatter.formatLecturerName(title: widget.lecturer.title, fullName: widget.lecturer.fullName)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        Text(
                          widget.lecturer.department,
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 24),

              // 1. Select Date (Preserves Preferred Date from Match if selected; otherwise nearest open slot)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('1. Consultation Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  if (_dateLockedFromMatch)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'From Match',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                      ),
                    )
                  else if (_allFutureSlots.isNotEmpty)
                    Text(
                      '${_availableDatesSet.length} days with open slots',
                      style: const TextStyle(fontSize: 11, color: AppColors.success, fontWeight: FontWeight.w600),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate.isBefore(now) ? now : _selectedDate,
                    firstDate: now,
                    lastDate: now.add(const Duration(days: 60)),
                  );
                  if (picked != null) {
                    setState(() {
                      _selectedDate = picked;
                      _dateLockedFromMatch = false;
                    });
                    _loadSlotsForSelectedDate();
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: _dateLockedFromMatch ? const Color(0xFFF0FDF4) : Colors.white,
                    border: Border.all(
                      color: _dateLockedFromMatch
                          ? const Color(0xFF86EFAC)
                          : AppColors.primary.withValues(alpha: 0.4),
                      width: 1.2,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _dateLockedFromMatch ? Icons.check_circle : Icons.calendar_month,
                        color: _dateLockedFromMatch ? AppColors.success : AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          DateFormat('EEEE, d MMMM yyyy').format(_selectedDate),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: _dateLockedFromMatch ? const Color(0xFF166534) : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const Text(
                        'Change Date',
                        style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 2. Select Available Slot
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('2. Select Available Time Slot', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  if (widget.initialTimeRange == 'MORNING' || widget.initialTimeRange == 'AFTERNOON')
                    GestureDetector(
                      onTap: () => setState(() {
                        _applyTimeWindowFilter = !_applyTimeWindowFilter;
                        _selectedSlot = null;
                      }),
                      child: Text(
                        _applyTimeWindowFilter
                            ? '${widget.initialTimeRange == 'MORNING' ? 'Morning' : 'Afternoon'} only · Show all'
                            : 'Filter ${widget.initialTimeRange == 'MORNING' ? 'Morning' : 'Afternoon'}',
                        style: const TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (_isLoadingSlots)
                const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
              else if (currentSlots.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.event_busy, color: AppColors.warning, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _applyTimeWindowFilter && allDaySlots.isNotEmpty
                                  ? 'No ${widget.initialTimeRange == 'MORNING' ? 'morning' : 'afternoon'} slots on this date (${allDaySlots.length} available at other times).'
                                  : 'No available consultation slots on this date.',
                              style: const TextStyle(color: Color(0xFF92400E), fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _applyTimeWindowFilter && allDaySlots.isNotEmpty
                                ? TextButton(
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      alignment: Alignment.centerLeft,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: () => setState(() => _applyTimeWindowFilter = false),
                                    child: const Text('Show all times on this date', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  )
                                : Text(
                                    _allFutureSlots.isEmpty
                                        ? 'No available consultation slots at the moment.'
                                        : 'Try choosing another date or join the waiting list.',
                                    style: const TextStyle(color: Color(0xFF92400E), fontSize: 11.5),
                                  ),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.queue, size: 14),
                            label: const Text('Join Waitlist', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            onPressed: () {
                              Navigator.pop(context);
                              showDialog(
                                context: context,
                                builder: (_) => JoinWaitlistDialog(
                                  lecturer: widget.lecturer,
                                  initialDate: _selectedDate,
                                  initialCategoryId: _selectedCategoryId,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: currentSlots.map((slot) {
                    final isSelected = _selectedSlot?.id == slot.id;
                    return ChoiceChip(
                      label: Text(slot.formattedTimeRange),
                      selected: isSelected,
                      selectedColor: AppColors.primary,
                      backgroundColor: const Color(0xFFF1F5F9),
                      side: BorderSide(
                        color: isSelected ? AppColors.primary : const Color(0xFFCBD5E1),
                        width: isSelected ? 1.5 : 1.0,
                      ),
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : const Color(0xFF1E293B),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        fontSize: 12.5,
                      ),
                      onSelected: (selected) {
                        setState(() {
                          _selectedSlot = selected ? slot : null;
                          _slotError = null;
                        });
                      },
                    );
                  }).toList(),
                ),

              // Inline slot validation error
              if (_slotError != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.error, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      _slotError!,
                      style: const TextStyle(color: AppColors.error, fontSize: 12),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),

              // 3. Consultation Category (Hide dropdown if prefilled from recommendation)
              const Text('3. Consultation Category', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              if (hasCategoryPrefilled) ...[
                // Compact Read-Only summary chip - category preserved internally without duplicate dropdown
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle, size: 16, color: AppColors.success),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.initialCategoryName ?? 'Category Selected',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF166534),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'From Match',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Filtered Dropdown showing only categories relevant to this lecturer
                AppDropdownFormField<int>(
                  initialValue: relevantCategories.any((c) => c.id == _selectedCategoryId)
                      ? _selectedCategoryId
                      : null,
                  hintText: 'Select a consultation category...',
                  items: relevantCategories.map((cat) {
                    return AppDropdownItem<int>(
                      value: cat.id,
                      label: cat.name,
                    );
                  }).toList(),
                  onSelectionChanged: (val) {
                    setState(() => _selectedCategoryId = val);
                    if (_formSubmitted) _formKey.currentState?.validate();
                  },
                  validator: (val) => val == null ? 'Please select a consultation category' : null,
                ),
              ],
              const SizedBox(height: 14),

              // 4. Title & Details (Topic prefilled from recommendations if entered)
              const Text('4. Consultation Topic & Needs', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Consultation Subject / Title',
                  hintText: 'e.g. FYP Method Review, Deep Learning Model Tuning',
                ),
                validator: (val) => val == null || val.trim().isEmpty ? 'Title is required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Detailed Questions / Specific Needs',
                  hintText: 'Provide context on the issue or topic you want to discuss with the lecturer...',
                ),
                validator: (val) => val == null || val.trim().isEmpty ? 'Description is required' : null,
              ),
              const SizedBox(height: 14),

              // 5. Consultation Mode (Physical vs Online)
              const Text('5. Preferred Consultation Mode', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'PHYSICAL', icon: Icon(Icons.room, size: 16), label: Text('Physical')),
                  ButtonSegment(value: 'ONLINE', icon: Icon(Icons.videocam, size: 16), label: Text('Online')),
                ],
                selected: {_mode},
                onSelectionChanged: (Set<String> newSelection) {
                  setState(() {
                    _mode = newSelection.first;
                  });
                },
              ),
              const SizedBox(height: 8),
              // Read-only location/meeting info — student cannot set these
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  border: Border.all(color: AppColors.cardBorder),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _mode == 'PHYSICAL' ? Icons.location_on_outlined : Icons.videocam_outlined,
                      color: AppColors.textSecondary,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _mode == 'PHYSICAL'
                            ? (widget.lecturer.officeLocation.isNotEmpty
                                ? widget.lecturer.officeLocation
                                : 'Location will be confirmed by the lecturer.')
                            : 'Meeting link will be provided by the lecturer after approval.',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Submit Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: consultationProvider.isLoading ? null : _submitBooking,
                icon: const Icon(Icons.send, size: 18),
                label: consultationProvider.isLoading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Submit Consultation Request', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
