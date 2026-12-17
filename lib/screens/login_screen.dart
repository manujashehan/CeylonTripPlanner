import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'driver_applications.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  static const _roleLabels = {
    'customer': 'Customer',
    'driver': 'Driver',
    'admin': 'Admin',
  };

  String _selectedRole = 'customer';
  bool _hidePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool _validEmail(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _resetPassword() async {
    if (_isLoading) return;

    final email = _emailController.text.trim();
    if (!_validEmail(email)) {
      _showMessage('Enter your registered email address first.');
      return;
    }

    const sentMessage =
        'If an account exists for this email, a reset link will be sent. '
        'Check your inbox and spam folder.';

    setState(() => _isLoading = true);

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) _showMessage(sentMessage);
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;

      switch (error.code) {
        case 'user-not-found':
          _showMessage(sentMessage);
          break;
        case 'network-request-failed':
          _showMessage('Check your internet connection and try again.');
          break;
        case 'too-many-requests':
          _showMessage('Too many requests. Please try again later.');
          break;
        default:
          _showMessage('Unable to send a reset link. Try again.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _login({bool apply = false}) async {
    if (_isLoading) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final selectedRole = _selectedRole;

    if (!_validEmail(email)) {
      _showMessage('Please enter a valid email address.');
      return;
    }

    if (password.isEmpty) {
      _showMessage('Please enter your password.');
      return;
    }

    setState(() => _isLoading = true);
    final auth = FirebaseAuth.instance;

    try {
      final credential = await auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = credential.user!;

      if (apply) {
        String message;
        try {
          await DriverApplications.submit(user);
          message = 'Application submitted. Sign in as Driver after approval.';
        } on StateError catch (error) {
          message = error.message;
        } on FirebaseException {
          message = 'Unable to submit your application. Please try again.';
        } finally {
          await auth.signOut();
        }

        if (mounted) _showMessage(message);
        return;
      }

      String? accountRole;
      try {
        final profile = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get(const GetOptions(source: Source.server));

        // Existing accounts without a profile use the Customer flow.
        accountRole = profile.exists
            ? (profile.data()?['role']?.toString())
            : 'customer';
      } on FirebaseException {
        await auth.signOut();
        if (mounted) {
          _showMessage('Unable to verify your account role. Try again.');
        }
        return;
      }

      if (accountRole != selectedRole) {
        await auth.signOut();
        if (mounted) {
          _showMessage(
            'This account cannot sign in as ${_roleLabels[selectedRole]}.',
          );
        }
        return;
      }

      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/dashboard');
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;

      if (error.code == 'network-request-failed') {
        _showMessage('Check your internet connection.');
      } else if (error.code == 'too-many-requests') {
        _showMessage('Too many attempts. Please try again later.');
      } else {
        _showMessage('Unable to sign in. Check your email and password.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openRegistration() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const RegisterScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final roleLabel = _roleLabels[_selectedRole]!;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 42),
            const CircleAvatar(
              radius: 40,
              backgroundColor: Color(0xFF006D77),
              child: Icon(Icons.travel_explore, size: 42, color: Colors.white),
            ),
            const SizedBox(height: 16),
            const Text(
              'Ceylon Trip Planner',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF073B44),
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Welcome Back',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text('Sign in as'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final role in _roleLabels.entries)
                  ChoiceChip(
                    label: Text(role.value),
                    selected: _selectedRole == role.key,
                    onSelected: _isLoading
                        ? null
                        : (_) => setState(() => _selectedRole = role.key),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email Address',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              obscureText: _hidePassword,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _hidePassword ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _hidePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: () {
                    setState(() => _hidePassword = !_hidePassword);
                  },
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _isLoading ? null : _resetPassword,
                child: const Text('Forgot Password?'),
              ),
            ),
            FilledButton.icon(
              onPressed: _isLoading ? null : () => _login(),
              icon: const Icon(Icons.login),
              label: Text(_isLoading ? 'Please wait…' : '$roleLabel Sign In'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_selectedRole == 'customer')
              TextButton(
                onPressed: _isLoading ? null : _openRegistration,
                child: const Text('Create Customer Account'),
              ),
            if (_selectedRole == 'driver') ...[
              const Text(
                'Use your Customer account to apply for driver access.',
                textAlign: TextAlign.center,
              ),
              TextButton(
                onPressed: _isLoading ? null : () => _login(apply: true),
                child: const Text('Apply as Driver'),
              ),
              TextButton(
                onPressed: _isLoading
                    ? null
                    : () => setState(() => _selectedRole = 'customer'),
                child: const Text('Create a Customer account first'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
