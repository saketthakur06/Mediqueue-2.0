import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:mediq/core/constants/app_colors.dart';
import 'package:mediq/core/constants/app_strings.dart';

class TokenStatusScreen extends StatefulWidget {
  const TokenStatusScreen({super.key});

  @override
  State<TokenStatusScreen> createState() => _TokenStatusScreenState();
}

class _TokenStatusScreenState extends State<TokenStatusScreen> {
  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  int _currentToken = 0;
  final String _currentStatus = 'Waiting';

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

    // We can also listen to specific patient status if we had their token ID
    // keeping it simple for now as per instructions "See current token being served"
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live Token Status')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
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
            const SizedBox(height: 40),
            const Text(
              'Your Token: 0', // Placeholder, ideally fetch from user's last booking
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text(
              'Estimated Wait: 15 mins',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
