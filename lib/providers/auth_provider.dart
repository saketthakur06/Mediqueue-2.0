import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:mediq/models/user_model.dart';
import 'package:mediq/services/auth_service.dart';

class AuthProvider with ChangeNotifier {
  final AuthService _authService = AuthService();
  UserModel? _userModel;
  bool _isLoading = false;

  UserModel? get userModel => _userModel;
  bool get isLoading => _isLoading;

  void setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  // Initialize: Check if user is logged in and fetch details
  Future<void> init() async {
    setLoading(true);
    try {
      User? currentUser = _authService.currentUser;
      if (currentUser != null) {
        await _fetchUserData(currentUser.uid);
      }
    } catch (e) {
      print("Error initializing auth: $e");
      // If permission denied or other error, we might want to sign out or just let them stay at login
      // For now, catching it prevents the crash.
    } finally {
      setLoading(false);
    }
  }

  Future<void> _fetchUserData(String uid) async {
    _userModel = await _authService.getUserData(uid);
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    setLoading(true);
    try {
      UserCredential cred = await _authService.signIn(email, password);
      await _fetchUserData(cred.user!.uid);
    } catch (e) {
      rethrow;
    } finally {
      setLoading(false);
    }
  }

  Future<void> register(String email, String password) async {
    setLoading(true);
    try {
      await _authService.register(email, password);
      // Note: User data is not saved here yet, will be saved after role selection
    } catch (e) {
      rethrow;
    } finally {
      setLoading(false);
    }
  }

  Future<void> completeRegistration(
    String email,
    String? name,
    String role,
  ) async {
    setLoading(true);
    try {
      User? currentUser = _authService.currentUser;
      if (currentUser != null) {
        UserModel newUser = UserModel(
          uid: currentUser.uid,
          email: email,
          displayName: name,
          role: role,
        );
        await _authService.saveUserData(newUser);
        _userModel = newUser;
        notifyListeners();
      }
    } catch (e) {
      rethrow;
    } finally {
      setLoading(false);
    }
  }

  Future<void> logout() async {
    await _authService.signOut();
    _userModel = null;
    notifyListeners();
  }
}
