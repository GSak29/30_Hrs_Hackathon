import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/app_colors.dart';
import '../widgets/glass_panel.dart';
import '../widgets/glass_input.dart';
import '../widgets/custom_button.dart';
import 'layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController(text: "admin@farmcare.com");
  final _passwordController = TextEditingController(text: "admin123");
  
  bool _isLogin = true;
  String? _error;
  bool _isLoading = false;

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() {
      _error = null;
      _isLoading = true;
    });

    try {
      if (_isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
      // main.dart auth state listener will handle navigation
    } on FirebaseAuthException catch (err) {
      setState(() {
        if (err.code == 'invalid-credential' || err.code == 'user-not-found') {
          _error = 'Account not found! Please contact your administrator for access.';
        } else {
          _error = err.message ?? 'Authentication failed';
        }
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: GlassPanel(
              padding: const EdgeInsets.all(40.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo/Header
                  Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          color: Color(0x1A10B981), // rgba(16, 185, 129, 0.1)
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.leaf, // Sprout equivalent
                          size: 48,
                          color: AppColors.primaryBase,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ShaderMask(
                        shaderCallback: (bounds) => AppColors.textGradient.createShader(bounds),
                        child: const Text(
                          'FarmCare',
                          style: TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.white, // Required for ShaderMask
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Welcome back, farmer.',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // Error Message
                  if (_error != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: const Color(0x1AEF4444), // rgba(239, 68, 68, 0.1)
                        border: Border.all(color: AppColors.dangerBase),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: AppColors.dangerBase, fontSize: 14),
                      ),
                    ),

                  // Form
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Email', style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
                        const SizedBox(height: 8),
                        GlassInput(
                          controller: _emailController,
                          hintText: 'farmer@example.com',
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) => v!.isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 16),
                        const Text('Password', style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
                        const SizedBox(height: 8),
                        GlassInput(
                          controller: _passwordController,
                          hintText: '••••••••',
                          obscureText: true,
                          validator: (v) => v!.isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 32),
                        CustomButton(
                          onPressed: _handleSubmit,
                          isLoading: _isLoading,
                          child: Text(_isLoading ? 'Processing...' : 'Secure Login'),
                        ),
                      ],
                    ),
                  ),

                  // Removed registration toggle as requested
                  /*
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _isLogin = !_isLogin;
                        _error = null;
                      });
                    },
                    child: Text(
                      _isLogin ? 'Need an account? Register' : 'Already registered? Login',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        color: AppColors.textSecondary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  */
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
