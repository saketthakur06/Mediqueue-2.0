import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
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
}
