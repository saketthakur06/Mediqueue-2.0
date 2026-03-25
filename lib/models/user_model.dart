class UserModel {
  final String uid;
  final String email;
  final String? displayName;
  final String role; // 'patient' or 'doctor'

  UserModel({
    required this.uid,
    required this.email,
    this.displayName,
    required this.role,
    this.licenseNumber,
  });

  final String? licenseNumber;

  factory UserModel.fromMap(Map<String, dynamic> data, String uid) {
    return UserModel(
      uid: uid,
      email: data['email'] ?? '',
      displayName: data['displayName'],
      role: data['role'] ?? 'patient',
      licenseNumber: data['licenseNumber'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'displayName': displayName,
      'role': role,
      'licenseNumber': licenseNumber,
    };
  }
}
