import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'package:mediq/core/constants/app_colors.dart';
import 'package:mediq/core/constants/app_strings.dart';
import 'package:mediq/models/appointment_model.dart';
import 'package:mediq/providers/auth_provider.dart';
import 'package:provider/provider.dart';

class TokenStatusScreen extends StatefulWidget {
  const TokenStatusScreen({super.key});

  @override
  State<TokenStatusScreen> createState() => _TokenStatusScreenState();
}

class _TokenStatusScreenState extends State<TokenStatusScreen> {
  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  int? _currentToken;
  int? _patientToken;
  String? _patientStatus;
  int _estimatedWaitMins = 0;
  bool _emergencyActive = false;

  @override
  void initState() {
    super.initState();
    _listenToConsole();
    _listenToAppointments();
  }

  // Listen to /console for currentToken and emergencyActive
  void _listenToConsole() {
    _db.child('console').onValue.listen((event) {
      if (event.snapshot.exists && mounted) {
        final data = Map<String, dynamic>.from(event.snapshot.value as Map);
        setState(() {
          _currentToken = data['currentToken'] as int? ?? 0;
          _emergencyActive = data['emergencyActive'] as bool? ?? false;
        });
      }
    });
  }

  // Listen to /appointments/{today} for patient-specific data
  void _listenToAppointments() {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final user = Provider.of<AuthProvider>(context, listen: false).userModel;

    _db.child('appointments').child(today).onValue.listen((event) {
      if (event.snapshot.exists) {
        final data = Map<String, dynamic>.from(event.snapshot.value as Map);
        List<AppointmentModel> appointments = [];
        data.forEach((key, value) {
          appointments.add(AppointmentModel.fromMap(Map<String, dynamic>.from(value), key));
        });

        // Sort by token number
        appointments.sort((a, b) => a.tokenNumber.compareTo(b.tokenNumber));

        final waiting = appointments.where((a) => a.status == 'waiting').toList();

        int? patientToken;
        String? patientStatus;
        int estimatedWait = 0;

        if (user != null) {
          final myAppointments = appointments.where((a) => a.patientId == user.uid).toList();
          if (myAppointments.isNotEmpty) {
            final myTodayAppt = myAppointments.first;
            patientToken = myTodayAppt.tokenNumber;
            patientStatus = myTodayAppt.status;

            if (myTodayAppt.status == 'waiting' && waiting.isNotEmpty) {
              final appointmentsAhead = waiting.where((a) => a.tokenNumber < patientToken!).length;
              estimatedWait = appointmentsAhead * 15;
            }
          }
        }

        if (mounted) {
          setState(() {
            _patientToken = patientToken;
            _patientStatus = patientStatus;
            _estimatedWaitMins = estimatedWait;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _patientToken = null;
            _patientStatus = null;
            _estimatedWaitMins = 0;
          });
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live Token Status')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Emergency overlay
            if (_emergencyActive) ...[
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.red.shade700, Colors.red.shade500],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.red.withOpacity(0.4),
                      blurRadius: 12,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Column(
                  children: [
                    Icon(Icons.emergency, color: Colors.white, size: 48),
                    SizedBox(height: 12),
                    Text(
                      '⚠ Queue Delayed Due to Emergency',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Please wait. We will resume shortly.',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
            ],
            const Text(
              AppStrings.currentServing,
              style: TextStyle(fontSize: 24, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(
                color: _emergencyActive ? Colors.red.shade600 : AppColors.primary,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: (_emergencyActive ? Colors.red : AppColors.primary).withOpacity(0.4),
                    blurRadius: 20,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: Text(
                _currentToken != null && _currentToken! > 0 ? '$_currentToken' : '-',
                style: const TextStyle(
                  fontSize: 80,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 40),
            Text(
              _patientToken != null
                  ? 'Your Token: $_patientToken (${_patientStatus?.toUpperCase()})'
                  : 'You have no appointments today',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (_patientToken != null && _patientStatus == 'waiting')
              Text(
                _emergencyActive
                    ? 'Wait time paused due to emergency'
                    : 'Estimated Wait: $_estimatedWaitMins mins',
                style: TextStyle(
                  fontSize: 16,
                  color: _emergencyActive ? Colors.red : Colors.grey,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
