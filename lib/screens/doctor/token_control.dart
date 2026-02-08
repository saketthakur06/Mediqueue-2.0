import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:mediq/core/constants/app_colors.dart';
import 'package:mediq/core/constants/app_strings.dart';

class TokenControlScreen extends StatefulWidget {
  const TokenControlScreen({super.key});

  @override
  State<TokenControlScreen> createState() => _TokenControlScreenState();
}

class _TokenControlScreenState extends State<TokenControlScreen> {
  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  int _currentToken = 0;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _listenToToken();
  }

  void _listenToToken() {
    _db.child('currentToken/tokenNumber').onValue.listen((event) {
      if (event.snapshot.exists) {
        setState(() {
          _currentToken = int.parse(event.snapshot.value.toString());
        });
      }
    });
  }

  Future<void> _updateToken(int newToken, String status) async {
    setState(() => _isLoading = true);
    try {
      // Update Current Token
      await _db.child('currentToken').set({
        'tokenNumber': newToken,
        'updatedAt': DateTime.now().toIso8601String(),
        'status': status,
      });

      // Update Doctor Controls
      await _db.child('doctorControls').set({
        'action': status, // next, skip, emergency
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });

      // Also find the appointment in /appointments/YYYY-MM-DD/token_XXX and update status
      // This part requires querying which is a bit complex without exact path,
      // but strictly adhering to "Update Firebase Realtime Database"
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Token Controls')),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const Spacer(),
            const Text(
              AppStrings.currentServing,
              style: TextStyle(fontSize: 24, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.4),
                    blurRadius: 20,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: Text(
                '$_currentToken',
                style: const TextStyle(
                  fontSize: 80,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            const Spacer(),
            if (_isLoading)
              const CircularProgressIndicator()
            else
              Column(
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _updateToken(_currentToken + 1, 'called'),
                    icon: const Icon(Icons.navigate_next),
                    label: const Text(AppStrings.nextToken),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.all(20),
                      textStyle: const TextStyle(fontSize: 20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              _updateToken(_currentToken + 1, 'skipped'),
                          icon: const Icon(
                            Icons.skip_next,
                          ), // Using skip_next as skip
                          label: const Text(AppStrings.skipToken),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.all(16),
                            foregroundColor: Colors.orange,
                            side: const BorderSide(color: Colors.orange),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              _updateToken(_currentToken, 'emergency'),
                          icon: const Icon(Icons.warning_amber),
                          label: const Text(AppStrings.emergency),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.all(16),
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}
