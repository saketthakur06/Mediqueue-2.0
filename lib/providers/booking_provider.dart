import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';
import 'package:mediq/models/appointment_model.dart';
import 'package:mediq/services/network_service.dart';

class BookingProvider with ChangeNotifier {
  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  bool _isLoading = false;

  bool get isLoading => _isLoading;

  void setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  // Get next token number for a date
  Future<int> getNextToken(String date) async {
    final snapshot = await _db.child('appointments').child(date).get();
    if (snapshot.exists) {
      return snapshot.children.length + 1;
    }
    return 1;
  }

  // Book Appointment
  Future<void> bookAppointment(AppointmentModel appointment) async {
    setLoading(true);
    try {
      if (!await NetworkService.isConnected()) {
        throw 'No Internet Connection';
      }

      // 1. Get next token to be safe (though simple logic here)
      // In production, use transactions to prevent race conditions
      int nextToken = await getNextToken(appointment.date);

      // Update the model with the correct token
      final newAppointment = AppointmentModel(
        id: appointment.id,
        patientId: appointment.patientId,
        patientName: appointment.patientName,
        date: appointment.date,
        timeSlot: appointment.timeSlot,
        tokenNumber: nextToken, // server-side logic preferred usually
        status: appointment.status,
      );

      // 2. Save to /appointments/YYYY-MM-DD/token_XXX
      String tokenKey = 'token_${nextToken.toString().padLeft(3, '0')}';

      await _db
          .child('appointments')
          .child(appointment.date)
          .child(tokenKey)
          .set(newAppointment.toMap());

      // Also save reference under user? Maybe later.
    } catch (e) {
      rethrow;
    } finally {
      setLoading(false);
    }
  }

  // Stream current token being served
  Stream<DatabaseEvent> getCurrentTokenStream() {
    return _db.child('currentToken').onValue;
  }

  // Get appointments for a specific date range (7 days)
  Future<Map<String, List<AppointmentModel>>> getWeeklyAppointments() async {
    final today = DateTime.now();
    Map<String, List<AppointmentModel>> weeklyAppointments = {};

    for (int i = 0; i < 7; i++) {
      final date = today.add(Duration(days: i));
      final dateString = DateFormat('yyyy-MM-dd').format(date);
      final appointments = await getAppointmentsForDate(dateString);

      if (appointments.isNotEmpty) {
        weeklyAppointments[dateString] = appointments;
      }
    }
    return weeklyAppointments;
  }

  // Get appointments for a date
  Future<List<AppointmentModel>> getAppointmentsForDate(String date) async {
    final snapshot = await _db.child('appointments').child(date).get();
    if (snapshot.exists) {
      final data = Map<String, dynamic>.from(snapshot.value as Map);
      List<AppointmentModel> appointments = [];
      data.forEach((key, value) {
        appointments.add(
          AppointmentModel.fromMap(Map<String, dynamic>.from(value), key),
        );
      });
      // Sort by token number
      appointments.sort((a, b) => a.tokenNumber.compareTo(b.tokenNumber));
      return appointments;
    }
    return [];
  }

  // Mark appointment as completed (Next)
  Future<void> markAsCompleted(AppointmentModel appointment) async {
    setLoading(true);
    try {
      // Update status
      await _db
          .child('appointments')
          .child(appointment.date)
          .child(appointment.id)
          .update({'status': 'completed'});

      // Increment current token served
      // In a real app, you'd logic to find the *next* waiting token
    } catch (e) {
      rethrow;
    } finally {
      setLoading(false);
    }
  }

  // Skip appointment (Move to end)
  Future<void> skipAppointment(AppointmentModel appointment) async {
    setLoading(true);
    try {
      // 1. Get last token number for the day
      int lastToken = await getNextToken(appointment.date) - 1;
      int newToken = lastToken + 1;

      // 2. Create new entry with new token (or update existing)
      // Ideally remove old and add new to "end" of queue
      // For simplicity, we just update token number and keep status waiting
      // NOTE: This changes the key/order.

      // Better approach for RTDB: Delete old key, add new key
      await _db
          .child('appointments')
          .child(appointment.date)
          .child(appointment.id)
          .remove();

      String newTokenKey = 'token_${newToken.toString().padLeft(3, '0')}';
      final updatedAppointment = AppointmentModel(
        id: newTokenKey,
        patientId: appointment.patientId,
        patientName: appointment.patientName,
        date: appointment.date,
        timeSlot: appointment
            .timeSlot, // Time remains same? Or shifts? User didn't specify, assuming just queue order
        tokenNumber: newToken,
        status: 'waiting',
      );

      await _db
          .child('appointments')
          .child(appointment.date)
          .child(newTokenKey)
          .set(updatedAppointment.toMap());

      // TODO: Notify patient (Cloud Function trigger usually)
    } catch (e) {
      rethrow;
    } finally {
      setLoading(false);
    }
  }

  // Trigger Emergency (Delay all slots)
  Future<void> triggerEmergency(String date, int delayMinutes) async {
    setLoading(true);
    try {
      final appointments = await getAppointmentsForDate(date);
      final waitingAppointments = appointments
          .where((a) => a.status == 'waiting')
          .toList();

      Map<String, Object> updates = {};

      for (var appt in waitingAppointments) {
        // Parse current time slot
        // Format: "09:00 AM"
        DateFormat format = DateFormat('hh:mm a');
        DateTime dt = format.parse(appt.timeSlot);
        DateTime delayedDt = dt.add(Duration(minutes: delayMinutes));
        String newTimeSlot = format.format(delayedDt);

        updates['/appointments/$date/${appt.id}/timeSlot'] = newTimeSlot;
      }

      if (updates.isNotEmpty) {
        await _db.update(updates);
      }

      // TODO: Notify all patients
    } catch (e) {
      rethrow;
    } finally {
      setLoading(false);
    }
  }
}
