import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../auth/presentation/providers/auth_provider_simple.dart';
import '../../../prescriptions/data/repositories/prescriptions_repository.dart';
import '../../../prescriptions/domain/models/prescription.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../domain/models/appointment.dart';

/// Doctor workspace screen for managing appointments, availability slots, and prescriptions.
class DoctorDashboardScreen extends ConsumerStatefulWidget {
  /// Creates a [DoctorDashboardScreen].
  const DoctorDashboardScreen({super.key});

  @override
  ConsumerState<DoctorDashboardScreen> createState() =>
      _DoctorDashboardScreenState();
}

class _DoctorDashboardScreenState extends ConsumerState<DoctorDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final AppointmentRepository _appointmentRepository;

  List<Appointment> _appointments = [];
  List<Prescription> _prescriptions = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _appointmentRepository = AppointmentRepository(
      apiClient: ref.read(apiClientProvider),
    );
    _loadDashboard();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final appointments = await _appointmentRepository.getAppointments();
      final prescriptions = await ref
          .read(prescriptionsRepositoryProvider)
          .getPrescriptions();
      if (!mounted) return;
      setState(() {
        _appointments = appointments;
        _prescriptions = prescriptions;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _createAvailabilitySlot() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (time == null || !mounted) return;

    final start = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    // Consultation slots are fixed at 30-minute intervals.
    final end = start.add(const Duration(minutes: 30));

    try {
      await _appointmentRepository.createSlot(startTime: start, endTime: end);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Added slot: ${date.day}/${date.month} at ${time.format(context)}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not create slot: $e')));
    }
  }

  Future<void> _openCreatePrescriptionDialog(Appointment appointment) async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _CreatePrescriptionDialog(appointment: appointment),
    );

    if (created == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Prescription published')));
      await _loadDashboard();
    }
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go(RouteNames.login);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(user?.displayName ?? 'Doctor Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDashboard,
          ),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.calendar_month), text: 'Appointments'),
            Tab(icon: Icon(Icons.schedule), text: 'Availability'),
            Tab(icon: Icon(Icons.receipt_long), text: 'Prescriptions'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton(
                      onPressed: _loadDashboard,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                _buildAppointmentsTab(theme),
                _buildAvailabilityTab(theme),
                _buildPrescriptionsTab(theme),
              ],
            ),
    );
  }

  Widget _buildAppointmentsTab(ThemeData theme) {
    if (_appointments.isEmpty) {
      return const Center(child: Text('No patient appointments yet.'));
    }

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: _appointments.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          final appt = _appointments[index];
          final patientLabel = appt.patientName?.isNotEmpty == true
              ? appt.patientName!
              : 'Patient';
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          patientLabel,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Chip(label: Text(appt.status.displayName)),
                    ],
                  ),
                  Text(
                    '${appt.dateText} • ${appt.timeText} • ${appt.type.displayName}',
                  ),
                  if (appt.patientPhone?.isNotEmpty == true)
                    Text('Phone: ${appt.patientPhone}'),
                  if (appt.symptoms?.isNotEmpty == true) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text('Symptoms: ${appt.symptoms}'),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (appt.type == AppointmentType.video &&
                          appt.status != AppointmentStatus.cancelled)
                        FilledButton.icon(
                          onPressed: () => context.push(
                            '/appointments/${appt.id}/video',
                            extra: appt,
                          ),
                          icon: const Icon(Icons.videocam),
                          label: const Text('Join Video Call'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _openCreatePrescriptionDialog(appt),
                        icon: const Icon(Icons.edit_note),
                        label: const Text('Prescribe'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAvailabilityTab(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Manage Consultation Slots',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  const Text(
                    'Add 30-minute consultation slots so patients can book video or in-person visits with you.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: _createAvailabilitySlot,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Availability Slot'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrescriptionsTab(ThemeData theme) {
    if (_prescriptions.isEmpty) {
      return const Center(child: Text('No prescriptions issued yet.'));
    }

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: _prescriptions.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          final rx = _prescriptions[index];
          return Card(
            child: ListTile(
              title: Text(rx.diagnosis),
              subtitle: Text(
                '${rx.medications.length} medication(s) • v${rx.version} • ${rx.isPublished ? "Published" : "Draft"}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  context.push(RouteNames.doctorPrescriptionDetailPath(rx.id)),
            ),
          );
        },
      ),
    );
  }
}

class _CreatePrescriptionDialog extends ConsumerStatefulWidget {
  const _CreatePrescriptionDialog({required this.appointment});

  final Appointment appointment;

  @override
  ConsumerState<_CreatePrescriptionDialog> createState() =>
      _CreatePrescriptionDialogState();
}

class _CreatePrescriptionDialogState
    extends ConsumerState<_CreatePrescriptionDialog> {
  final _diagnosisController = TextEditingController();
  final _medNameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _frequencyController = TextEditingController();
  final _durationController = TextEditingController();
  final _instructionsController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _diagnosisController.dispose();
    _medNameController.dispose();
    _dosageController.dispose();
    _frequencyController.dispose();
    _durationController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (_diagnosisController.text.trim().isEmpty ||
        _medNameController.text.trim().isEmpty) {
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(apiClientProvider)
          .post<Map<String, dynamic>>(
            '/prescriptions/',
            data: {
              'patient_id': widget.appointment.userId,
              'appointment_id': widget.appointment.id,
              'diagnosis': _diagnosisController.text.trim(),
              'medications': [
                {
                  'name': _medNameController.text.trim(),
                  // Provide standard defaults when optional prescription fields are left blank.
                  'dosage': _dosageController.text.trim().isEmpty
                      ? 'As directed'
                      : _dosageController.text.trim(),
                  'frequency': _frequencyController.text.trim().isEmpty
                      ? 'Once daily'
                      : _frequencyController.text.trim(),
                  'duration': _durationController.text.trim().isEmpty
                      ? '4 weeks'
                      : _durationController.text.trim(),
                },
              ],
              'instructions': _instructionsController.text.trim(),
              'publish_now': true,
            },
          );
      // Return true so the dashboard refreshes the prescriptions list.
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to publish: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'Prescribe for ${widget.appointment.patientName ?? "Patient"}',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _diagnosisController,
              decoration: const InputDecoration(labelText: 'Diagnosis *'),
            ),
            TextField(
              controller: _medNameController,
              decoration: const InputDecoration(labelText: 'Medication Name *'),
            ),
            TextField(
              controller: _dosageController,
              decoration: const InputDecoration(
                labelText: 'Dosage (e.g., Pea-sized amount)',
              ),
            ),
            TextField(
              controller: _frequencyController,
              decoration: const InputDecoration(
                labelText: 'Frequency (e.g., Once daily at night)',
              ),
            ),
            TextField(
              controller: _durationController,
              decoration: const InputDecoration(
                labelText: 'Duration (e.g., 4 weeks)',
              ),
            ),
            TextField(
              controller: _instructionsController,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Instructions'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSubmitting ? null : _publish,
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Publish'),
        ),
      ],
    );
  }
}
