class AppointmentModel {
  final String id;
  final String patientId;
  final String patientName;
  final String date; // YYYY-MM-DD
  final String timeSlot;
  final int tokenNumber;
  final String status; // waiting, called, skipped, completed

  AppointmentModel({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.date,
    required this.timeSlot,
    required this.tokenNumber,
    required this.status,
  });

  Map<String, dynamic> toMap() {
    return {
      'patientId': patientId,
      'patientName': patientName,
      'date': date,
      'timeSlot': timeSlot,
      'tokenNumber': tokenNumber,
      'status': status,
    };
  }

  factory AppointmentModel.fromMap(Map<String, dynamic> map, String id) {
    return AppointmentModel(
      id: id,
      patientId: map['patientId'] ?? '',
      patientName: map['patientName'] ?? '',
      date: map['date'] ?? '',
      timeSlot: map['timeSlot'] ?? '',
      tokenNumber: map['tokenNumber'] ?? 0,
      status: map['status'] ?? 'waiting',
    );
  }
}
