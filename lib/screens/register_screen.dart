import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  // Registration controllers
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _hidePassword = true;
  bool _hideConfirmPassword = true;
  bool _isLoading = false;
  String? _pendingUid;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // Display messages
  void _showMessage(String message) {
    FocusScope.of(context).unfocus();

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        backgroundColor: const Color(0xFF073B44),
      ),
    );
  }

  // Validate registration details
  bool _validateForm() {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    // Full name validation
    if (name.isEmpty) {
      _showMessage('Please enter your full name');
      return false;
    }

    // Email validation
    if (email.isEmpty) {
      _showMessage('Please enter your email address');
      return false;
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _showMessage('Please enter a valid email address');
      return false;
    }

    // Phone number validation
    if (phone.isEmpty) {
      _showMessage('Please enter your phone number');
      return false;
    }

    if (!RegExp(r'^07[0-9]{8}$').hasMatch(phone)) {
      _showMessage('Enter a valid mobile number (07XXXXXXXX)');
      return false;
    }

    // Password validation
    if (password.isEmpty) {
      _showMessage('Please enter a password');
      return false;
    }

    if (password.length < 6) {
      _showMessage('Password must contain at least 6 characters');
      return false;
    }

    // Confirm password validation
    if (confirmPassword.isEmpty) {
      _showMessage('Please confirm your password');
      return false;
    }

    if (password != confirmPassword) {
      _showMessage('Passwords do not match');
      return false;
    }

    return true;
  }

  // Register a new customer
  Future<void> _register() async {
    if (_isLoading || !_validateForm()) return;

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _isLoading = true;
    });

    try {
      // Create Firebase account
      if (_pendingUid == null) {
        final credential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);

        _pendingUid = credential.user!.uid;
      }

      final user = FirebaseAuth.instance.currentUser;

      if (user == null || user.uid != _pendingUid) {
        if (!mounted) return;
        _showMessage('Please sign in again.');
        return;
      }

      // Save customer details
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'name': name,
        'email': user.email,
        'phone': phone,
        'role': 'customer',
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;

      _showMessage('Account created successfully');

      // Open customer dashboard
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/dashboard',
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      if (e.code == 'email-already-in-use') {
        _showMessage('This email is already registered');
      } else if (e.code == 'weak-password') {
        _showMessage('Please enter a stronger password');
      } else if (e.code == 'invalid-email') {
        _showMessage('Invalid email address');
      } else if (e.code == 'network-request-failed') {
        _showMessage('Check your internet connection');
      } else {
        _showMessage('Registration failed: ${e.code}');
      }
    } on FirebaseException catch (e) {
      if (!mounted) return;

      _showMessage('Account created but profile not saved. Retry: ${e.code}');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),

      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 12),

            // Registration icon
            const CircleAvatar(
              radius: 36,
              backgroundColor: Color(0xFF006D77),
              child: Icon(
                Icons.person_add_alt_1,
                size: 36,
                color: Colors.white,
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'Join Ceylon Trip Planner',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: Color(0xFF073B44),
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              'Create your account to start exploring.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: Color(0xFF607D80)),
            ),

            const SizedBox(height: 28),

            // Registration form
            // Full name
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Full Name',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),

            const SizedBox(height: 16),

            // Email
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email Address',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),

            const SizedBox(height: 16),

            // Phone number
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone Number',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),

            const SizedBox(height: 16),

            // Password
            TextField(
              controller: _passwordController,
              obscureText: _hidePassword,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(
                    _hidePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: () {
                    setState(() {
                      _hidePassword = !_hidePassword;
                    });
                  },
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Confirm password
            TextField(
              controller: _confirmPasswordController,
              obscureText: _hideConfirmPassword,
              decoration: InputDecoration(
                labelText: 'Confirm Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(
                    _hideConfirmPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: () {
                    setState(() {
                      _hideConfirmPassword = !_hideConfirmPassword;
                    });
                  },
                ),
              ),
            ),

            const SizedBox(height: 24),
            // Create account button
            FilledButton.icon(
              onPressed: _isLoading ? null : _register,
              icon: const Icon(Icons.person_add_outlined),
              label: Text(
                _isLoading ? 'Creating Account...' : 'Create Account',
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Return to login
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('Already have an account? Sign In'),
            ),
          ],
        ),
      ),
    );
  }
}
