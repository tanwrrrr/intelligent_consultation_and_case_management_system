import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/consultation_models.dart';
import '../../providers/consultation_provider.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_time_wheel_picker.dart';

class LecturerSlotsScreen extends StatefulWidget {
  const LecturerSlotsScreen({super.key});

  @override
  State<LecturerSlotsScreen> createState() => _LecturerSlotsScreenState();
}

class _LecturerSlotsScreenState extends State<LecturerSlotsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<ConsultationProvider>(context, listen: false).fetchMySlots();
    });
  }

  void _showAddSlotDialog() {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    TimeOfDay startTime = const TimeOfDay(hour: 10, minute: 0);
    TimeOfDay endTime = const TimeOfDay(hour: 11, minute: 0);
    String recurrence = 'NONE';
    bool isSubmitting = false;
    String? localError;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setDialogState) {
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Add Availability Slot',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 16),
                      if (localError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: AppColors.errorLight,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: AppColors.error, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  localError!,
                                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Date selector
                      const Text('Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: isSubmitting
                            ? null
                            : () async {
                                final now = DateTime.now();
                                final today = DateTime(now.year, now.month, now.day);
                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate: selectedDate.isBefore(today) ? today : selectedDate,
                                  firstDate: today,
                                  lastDate: today.add(const Duration(days: 90)),
                                );
                                if (picked != null) {
                                  setDialogState(() {
                                    selectedDate = picked;
                                    final isToday = picked.year == now.year && picked.month == now.month && picked.day == now.day;
                                    if (isToday) {
                                      final nowMins = now.hour * 60 + now.minute;
                                      final curStartMins = startTime.hour * 60 + startTime.minute;
                                      if (curStartMins <= nowMins) {
                                        final nextStart = (((nowMins + 15) ~/ 15) * 15).clamp(0, 23 * 60);
                                        final nextEnd = (nextStart + 60).clamp(nextStart + 15, 23 * 60 + 55);
                                        startTime = TimeOfDay(hour: nextStart ~/ 60, minute: nextStart % 60);
                                        endTime = TimeOfDay(hour: nextEnd ~/ 60, minute: nextEnd % 60);
                                      }
                                    }
                                    localError = null;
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
                              const Icon(Icons.calendar_today, size: 18, color: AppColors.primary),
                              const SizedBox(width: 8),
                              Text(DateFormat('EEEE, d MMM yyyy').format(selectedDate)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Time range selectors
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Start Time', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                const SizedBox(height: 6),
                                InkWell(
                                  onTap: isSubmitting
                                      ? null
                                      : () async {
                                          final t = await showAppTimeWheelPicker(
                                            context: ctx,
                                            initialTime: startTime,
                                            title: 'Start Time',
                                            minuteInterval: 5,
                                          );
                                          if (t != null) {
                                            setDialogState(() {
                                              startTime = t;
                                              localError = null;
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
                                        const Icon(Icons.access_time, size: 18, color: AppColors.primary),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}',
                                          style: const TextStyle(fontWeight: FontWeight.w600),
                                        ),
                                      ],
                                    ),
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
                                const Text('End Time', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                const SizedBox(height: 6),
                                InkWell(
                                  onTap: isSubmitting
                                      ? null
                                      : () async {
                                          final t = await showAppTimeWheelPicker(
                                            context: ctx,
                                            initialTime: endTime,
                                            title: 'End Time',
                                            minuteInterval: 5,
                                          );
                                          if (t != null) {
                                            setDialogState(() {
                                              endTime = t;
                                              localError = null;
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
                                        const Icon(Icons.access_time, size: 18, color: AppColors.primary),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}',
                                          style: const TextStyle(fontWeight: FontWeight.w600),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Recurrence
                      const Text('Recurrence', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 6),
                      AppDropdown<String>(
                        value: recurrence,
                        items: const [
                          AppDropdownItem(value: 'NONE', label: 'One-time slot'),
                          AppDropdownItem(value: 'WEEKLY', label: 'Repeat weekly'),
                        ],
                        onChanged: (val) => setDialogState(() => recurrence = val),
                      ),
                      const SizedBox(height: 22),

                      // Actions row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
                                    final startMinutes = startTime.hour * 60 + startTime.minute;
                                    final endMinutes = endTime.hour * 60 + endTime.minute;

                                    if (endMinutes <= startMinutes) {
                                      setDialogState(() {
                                        localError = 'End time must be strictly after start time.';
                                      });
                                      return;
                                    }

                                    final provider = Provider.of<ConsultationProvider>(context, listen: false);

                                    // Client-side overlap pre-check (ignore past slots for new WEEKLY rules)
                                    for (final s in provider.mySlots) {
                                      final sameDate = s.slotDate == dateStr;
                                      final sameDayOfWeek = selectedDate.weekday == DateTime.tryParse(s.slotDate)?.weekday;
                                      final isOnOrAfterSelected = s.slotDate.compareTo(dateStr) >= 0;
                                      final relevant = sameDate ||
                                          (s.recurrenceType == 'WEEKLY' && sameDayOfWeek) ||
                                          (recurrence == 'WEEKLY' && sameDayOfWeek && isOnOrAfterSelected);

                                      if (relevant) {
                                        final sStart = s.startMinutes;
                                        final sEnd = s.endMinutes;
                                        if (startMinutes < sEnd && endMinutes > sStart) {
                                          setDialogState(() {
                                            localError = 'Overlaps with existing slot (${s.formattedTimeRange}) on this day.';
                                          });
                                          return;
                                        }
                                      }
                                    }

                                    setDialogState(() {
                                      isSubmitting = true;
                                      localError = null;
                                    });

                                    final startStr = '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}:00';
                                    final endStr = '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}:00';

                                    final messenger = ScaffoldMessenger.of(context);
                                    final ok = await provider.createSlot(
                                      slotDate: dateStr,
                                      startTime: startStr,
                                      endTime: endStr,
                                      recurrenceType: recurrence,
                                    );

                                    if (!mounted || !ctx.mounted) return;

                                    if (ok) {
                                      Navigator.pop(ctx);
                                      messenger.showSnackBar(
                                        const SnackBar(
                                          content: Text('Availability slot added successfully!'),
                                          backgroundColor: AppColors.success,
                                        ),
                                      );
                                    } else {
                                      setDialogState(() {
                                        isSubmitting = false;
                                        localError = provider.errorMessage ?? 'Failed to add slot.';
                                      });
                                    }
                                  },
                            icon: isSubmitting
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.add, size: 18),
                            label: Text(isSubmitting ? 'Adding...' : 'Add Slot'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        });
      },
    );
  }

  Future<void> _deleteSlot(ConsultationSlotModel slot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Slot'),
        content: Text('Remove availability slot on ${slot.slotDate} (${slot.formattedTimeRange})?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final provider = Provider.of<ConsultationProvider>(context, listen: false);
      final ok = await provider.deleteSlot(slot.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? 'Slot removed' : 'Failed to remove slot'),
            backgroundColor: ok ? AppColors.success : AppColors.error,
          ),
        );
      }
    }
  }

  // Group slots by date for display
  Map<String, List<ConsultationSlotModel>> _groupByDate(List<ConsultationSlotModel> slots) {
    final map = <String, List<ConsultationSlotModel>>{};
    for (final slot in slots) {
      map.putIfAbsent(slot.slotDate, () => []).add(slot);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ConsultationProvider>(context);
    final now = DateTime.now();
    final todayStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final currentTimeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:00';
    final slots = provider.mySlots.where((s) {
      if (s.slotDate.compareTo(todayStr) > 0) return true;
      if (s.slotDate == todayStr) {
        return s.endTime.compareTo(currentTimeStr) > 0;
      }
      return false;
    }).toList();
    final grouped = _groupByDate(slots);
    final sortedDates = grouped.keys.toList()..sort();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Availability Slots'),
        actions: [
          IconButton(icon: const Icon(Icons.add_alarm), onPressed: _showAddSlotDialog),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddSlotDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add Slot'),
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : slots.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.event_available, size: 64, color: AppColors.roleLecturer.withValues(alpha: 0.4)),
                      const SizedBox(height: 16),
                      const Text('No availability slots yet.', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      const Text(
                        'Add your available consultation time slots so students can book with you.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: _showAddSlotDialog,
                        icon: const Icon(Icons.add_alarm),
                        label: const Text('Add First Slot'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: sortedDates.length,
                  itemBuilder: (ctx, dateIdx) {
                    final date = sortedDates[dateIdx];
                    final daySlots = grouped[date]!;
                    DateTime? parsedDate;
                    try {
                      parsedDate = DateTime.parse(date);
                    } catch (_) {}

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            parsedDate != null
                                ? DateFormat('EEEE, d MMMM yyyy').format(parsedDate)
                                : date,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.primary),
                          ),
                        ),
                        ...daySlots.map((slot) => Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: slot.isAvailable
                                      ? AppColors.success.withValues(alpha: 0.15)
                                      : AppColors.warning.withValues(alpha: 0.15),
                                  child: Icon(
                                    slot.isAvailable ? Icons.event_available : Icons.event_busy,
                                    color: slot.isAvailable ? AppColors.success : AppColors.warning,
                                    size: 20,
                                  ),
                                ),
                                title: Text(
                                  slot.formattedTimeRange,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Row(
                                  children: [
                                    Text(
                                      slot.isAvailable ? 'Available' : 'Booked',
                                      style: TextStyle(
                                        color: slot.isAvailable ? AppColors.success : AppColors.warning,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (slot.recurrenceType != 'NONE') ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryLight,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'Weekly',
                                          style: const TextStyle(color: AppColors.primary, fontSize: 10, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                trailing: slot.isAvailable
                                    ? IconButton(
                                        icon: const Icon(Icons.delete_outline, color: AppColors.error),
                                        onPressed: () => _deleteSlot(slot),
                                      )
                                    : null,
                              ),
                            )),
                        const SizedBox(height: 8),
                      ],
                    );
                  },
                ),
    );
  }
}
