import 'package:flutter/material.dart';
import 'package:mediq/core/constants/app_colors.dart';
import 'package:mediq/core/constants/app_strings.dart';
import 'package:mediq/screens/auth/login_screen.dart';
import 'package:mediq/screens/auth/register_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _navigateToLogin(BuildContext context, String role) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LoginScreen(role: role)),
    );
  }

  void _navigateToRegister(BuildContext context, String role) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RegisterScreen(role: role)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Icon(
                Icons.medical_services_outlined,
                size: 80,
                color: AppColors.primary,
              ),
              const SizedBox(height: 24),
              const Text(
                AppStrings.appName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Welcome to MediQueue',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
              const Spacer(),
              const Text(
                'I am a...',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              _RoleButton(
                title: 'Patient',
                icon: Icons.person_outline,
                color: AppColors.secondary,
                onTap: () => _navigateToLogin(context, 'patient'),
                onRegister: () => _navigateToRegister(context, 'patient'),
              ),
              const SizedBox(height: 16),
              _RoleButton(
                title: 'Doctor',
                icon: Icons.medical_services_outlined,
                color: AppColors.primary,
                onTap: () => _navigateToLogin(context, 'doctor'),
                onRegister: () => _navigateToRegister(context, 'doctor'),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleButton extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback onRegister;

  const _RoleButton({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
    required this.onRegister,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          ListTile(
            leading: Icon(icon, color: color, size: 32),
            title: Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 8,
            ),
          ),
          Divider(height: 1, color: color.withOpacity(0.5)),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: onTap,
                  child: Text(
                    'Login',
                    style: TextStyle(color: color, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              Container(width: 1, height: 40, color: color.withOpacity(0.5)),
              Expanded(
                child: TextButton(
                  onPressed: onRegister,
                  child: Text(
                    'Register',
                    style: TextStyle(color: color, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
