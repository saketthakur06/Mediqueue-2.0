import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mediq/core/constants/app_colors.dart';
import 'package:mediq/models/appointment_model.dart';
import 'package:mediq/providers/booking_provider.dart';
import 'package:provider/provider.dart';

class TokenControlScreen extends StatefulWidget {
  const TokenControlScreen({super.key});

  @override
  State<TokenControlScreen> createState() => _TokenControlScreenState();
}

class _TokenControlScreenState extends State<TokenControlScreen> {
  AppointmentModel? currentAppointment;

  @override
  void initState() {
    super.initState();
    _loadCurrentAppointment();
  }

  Future<void> _loadCurrentAppointment() async {
    // Wrap in microtask to avoid setState during build if called immediately
    Future.microtask(() async {
      final provider = Provider.of<BookingProvider>(context, listen: false);
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final appointments = await provider.getAppointmentsForDate(today);

      // Find first 'waiting' appointment
      final waiting = appointments.where((a) => a.status == 'waiting').toList();

      if (mounted) {
        setState(() {
          currentAppointment = waiting.isNotEmpty ? waiting.first : null;
        });
      }
    });
  }

  Future<void> _handleNext() async {
    if (currentAppointment == null) return;
    try {
      await Provider.of<BookingProvider>(
        context,
        listen: false,
      ).markAsCompleted(currentAppointment!);
      await _loadCurrentAppointment(); // Load next
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Patient marked as completed')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _handleSkip() async {
    if (currentAppointment == null) return;
    try {
      await Provider.of<BookingProvider>(
        context,
        listen: false,
      ).skipAppointment(currentAppointment!);
      await _loadCurrentAppointment(); // Load next (skipped one moved to end)
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Patient skipped and moved to end')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _handleEmergency() async {
    // Show dialog to pick delay
    int? delay = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Emergency Delay'),
        content: const Text(
          'Select delay duration. This will push all remaining appointments back.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 15),
            child: const Text('15 Min'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 30),
            child: const Text('30 Min'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 60),
            child: const Text('1 Hour'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (delay != null) {
      try {
        final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        await Provider.of<BookingProvider>(
          context,
          listen: false,
        ).triggerEmergency(today, delay);

        await _loadCurrentAppointment(); // Reload to reflect changes if any

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Emergency delay of $delay mins applied')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isLoading = Provider.of<BookingProvider>(context).isLoading;

    return Scaffold(
      appBar: AppBar(title: const Text('Manage Tokens')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 2,
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: currentAppointment == null
                          ? const Center(
                              child: Text(
                                'No waiting patients',
                                style: TextStyle(
                                  fontSize: 20,
                                  color: Colors.grey,
                                ),
                              ),
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'Current Patient',
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Token #${currentAppointment!.tokenNumber}',
                                  style: const TextStyle(
                                    fontSize: 48,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  currentAppointment!.patientName,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Time: ${currentAppointment!.timeSlot}',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    color: AppColors.secondary,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  if (currentAppointment != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _handleSkip,
                            icon: const Icon(Icons.skip_next),
                            label: const Text('SKIP'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _handleNext,
                            icon: const Icon(Icons.check),
                            label: const Text('NEXT'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _handleEmergency,
                      icon: const Icon(Icons.warning_amber_rounded),
                      label: const Text('EMERGENCY DELAY'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
