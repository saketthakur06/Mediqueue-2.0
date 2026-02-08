import 'package:flutter/material.dart';
import 'package:mediq/core/constants/app_strings.dart';
import 'package:mediq/providers/auth_provider.dart';
import 'package:mediq/screens/auth/role_selection_screen.dart';
import 'package:provider/provider.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      // 1. Create Firebase Auth User
      await Provider.of<AuthProvider>(
        context,
        listen: false,
      ).register(_emailController.text.trim(), _passwordController.text.trim());

      if (!mounted) return;

      // 2. Navigate to Role Selection to complete profile
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => RoleSelectionScreen(
            email: _emailController.text.trim(),
            name: _nameController.text.trim(),
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Registration Failed: ${e.toString()}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = Provider.of<AuthProvider>(context).isLoading;

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.registerTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                        ),
                        validator: (v) => v!.isNotEmpty ? null : 'Required',
                      ),
                      const SizedBox(height: 16),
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
                        onPressed: _register,
                        child: const Text(AppStrings.registerButton),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
