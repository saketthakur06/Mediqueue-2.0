import 'package:flutter/material.dart';

import 'package:mediq/core/constants/app_colors.dart';
import 'package:mediq/core/constants/app_strings.dart';
import 'package:mediq/providers/auth_provider.dart';
import 'package:provider/provider.dart';

class RoleSelectionScreen extends StatefulWidget {
  final String email;
  final String? name;

  const RoleSelectionScreen({super.key, required this.email, this.name});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  Future<void> _selectRole(String role) async {
    try {
      await Provider.of<AuthProvider>(
        context,
        listen: false,
      ).completeRegistration(widget.email, widget.name, role);

      if (!mounted) return;

      // Navigate based on role
      if (role == 'patient') {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/patient_dashboard',
          (route) => false,
        );
      } else {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/doctor_dashboard',
          (route) => false,
        );
      }
    } catch (e) {
      print('Role Selection Error: $e'); // Debug print
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error selecting role: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose Your Role')),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'How will you use MediQueue?',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 48),
            _RoleCard(
              title: AppStrings.rolePatient,
              icon: Icons.person_outline,
              color: AppColors.secondary,
              onTap: () => _selectRole('patient'),
            ),
            const SizedBox(height: 24),
            _RoleCard(
              title: AppStrings.roleDoctor,
              icon: Icons.medical_services_outlined,
              color: AppColors.primary,
              onTap: () => _selectRole('doctor'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _RoleCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Card(
        elevation: 4,
        child: Container(
          height: 150,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              colors: [color.withOpacity(0.7), color],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 48, color: Colors.white),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
