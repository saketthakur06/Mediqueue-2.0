import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'package:mediq/core/constants/app_colors.dart';
import 'package:mediq/models/appointment_model.dart';

class AppointmentListScreen extends StatefulWidget {
  const AppointmentListScreen({super.key});

  @override
  State<AppointmentListScreen> createState() => _AppointmentListScreenState();
}

class _AppointmentListScreenState extends State<AppointmentListScreen> {
  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  final String _today = DateFormat('yyyy-MM-dd').format(DateTime.now());

  int _currentToken = 0;
  bool _emergencyActive = false;
  StreamSubscription<DatabaseEvent>? _consoleSubscription;

  @override
  void initState() {
    super.initState();
    _listenToConsole();
  }

  void _listenToConsole() {
    _consoleSubscription = _db.child('console').onValue.listen((event) {
      if (event.snapshot.exists && mounted) {
        final data = Map<String, dynamic>.from(event.snapshot.value as Map);
        setState(() {
          _currentToken = data['currentToken'] as int? ?? 0;
          _emergencyActive = data['emergencyActive'] as bool? ?? false;
        });
      }
    });
  }

  @override
  void dispose() {
    _consoleSubscription?.cancel();
    super.dispose();
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'completed':
        return AppColors.success;
      case 'called':
        return AppColors.info;
      case 'skipped':
        return Colors.orange;
      case 'waiting':
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Today\'s Queue'),
      ),
      body: Column(
        children: [
          // Console Status Header
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                colors: _emergencyActive
                    ? [Colors.red.shade700, Colors.red.shade500]
                    : [AppColors.primary, AppColors.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: (_emergencyActive ? Colors.red : AppColors.primary).withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_emergencyActive)
                  const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 28)
                else
                  const Icon(Icons.confirmation_number, color: Colors.white, size: 28),
                const SizedBox(width: 12),
                Text(
                  _emergencyActive
                      ? '⚠ EMERGENCY — Queue Paused'
                      : _currentToken > 0
                          ? 'Now Serving: Token #$_currentToken'
                          : 'No Active Token',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          // Real-time Appointment List
          Expanded(
            child: StreamBuilder<DatabaseEvent>(
              stream: _db.child('appointments').child(_today).onValue,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || !snapshot.data!.snapshot.exists) {
                  return const Center(
                    child: Text(
                      'No appointments for today',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  );
                }

                final data = Map<String, dynamic>.from(
                  snapshot.data!.snapshot.value as Map,
                );
                List<AppointmentModel> appointments = [];
                data.forEach((key, value) {
                  appointments.add(
                    AppointmentModel.fromMap(
                      Map<String, dynamic>.from(value),
                      key,
                    ),
                  );
                });

                // Sort: waiting first (by token), then completed
                appointments.sort((a, b) {
                  if (a.status == 'waiting' && b.status != 'waiting') return -1;
                  if (a.status != 'waiting' && b.status == 'waiting') return 1;
                  return a.tokenNumber.compareTo(b.tokenNumber);
                });

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: appointments.length,
                  itemBuilder: (context, index) {
                    final appt = appointments[index];
                    final isCurrent = appt.tokenNumber == _currentToken &&
                        appt.status == 'waiting';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      elevation: isCurrent ? 6 : 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: isCurrent
                            ? BorderSide(color: AppColors.primary, width: 2)
                            : BorderSide.none,
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isCurrent
                              ? AppColors.primary
                              : AppColors.primary.withOpacity(0.1),
                          child: Text(
                            '${appt.tokenNumber}',
                            style: TextStyle(
                              color: isCurrent ? Colors.white : AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          appt.patientName,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: appt.status == 'completed'
                                ? Colors.grey
                                : Colors.black,
                            decoration: appt.status == 'completed'
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        subtitle: Text(
                          'Time: ${appt.timeSlot}',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? AppColors.primary.withOpacity(0.15)
                                : _getStatusColor(appt.status).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isCurrent
                                  ? AppColors.primary
                                  : _getStatusColor(appt.status),
                            ),
                          ),
                          child: Text(
                            isCurrent ? 'CURRENT' : appt.status.toUpperCase(),
                            style: TextStyle(
                              color: isCurrent
                                  ? AppColors.primary
                                  : _getStatusColor(appt.status),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
