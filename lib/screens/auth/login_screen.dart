import 'package:flutter/material.dart';
import 'package:mediq/core/constants/app_strings.dart';
import 'package:mediq/providers/auth_provider.dart';
import 'package:mediq/screens/auth/register_screen.dart';
import 'package:provider/provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      await Provider.of<AuthProvider>(
        context,
        listen: false,
      ).login(_emailController.text.trim(), _passwordController.text.trim());

      if (!mounted) return;

      // Check role and navigate
      final user = Provider.of<AuthProvider>(context, listen: false).userModel;
      if (user != null) {
        if (user.role == 'patient') {
          Navigator.pushReplacementNamed(context, '/patient_dashboard');
        } else {
          Navigator.pushReplacementNamed(context, '/doctor_dashboard');
        }
      } else {
        // Fallback if data sync issue, maybe go to role selection or generic home
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('User role not found. Please contact support.'),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Login Failed: ${e.toString()}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = Provider.of<AuthProvider>(context).isLoading;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 48),
                const Text(
                  AppStrings.appName,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                const Text(
                  AppStrings.loginTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, color: Colors.grey),
                ),
                const SizedBox(height: 48),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: AppStrings.emailHint,
                        ),
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) =>
                            v!.contains('@') ? null : 'Invalid Email',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordController,
                        decoration: const InputDecoration(
                          labelText: AppStrings.passwordHint,
                        ),
                        obscureText: true,
                        validator: (v) =>
                            v!.length > 5 ? null : 'Password too short',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton(
                        onPressed: _login,
                        child: const Text(AppStrings.loginButton),
                      ),
                const SizedBox(height: 24), // Replaced Spacer
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const RegisterScreen()),
                    );
                  },
                  child: const Text(AppStrings.dontHaveAccount),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
