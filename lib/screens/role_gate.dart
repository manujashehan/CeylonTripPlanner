import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'admin_dashboard.dart';
import 'driver_dashboard.dart';
import 'login_screen.dart';
import 'profile_screen.dart';

class RoleGate extends StatelessWidget {
  const RoleGate({super.key, required this.customer});

  final Widget customer;

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      return const LoginScreen();
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _accessIssue(context, 'Unable to load account details.');
        }

        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final profile = snapshot.data!.data();
        if (profile == null) {
          return const ProfileScreen();
        }

        switch (profile['role']) {
          case 'customer':
            return customer;
          case 'admin':
            return const AdminDashboard();
          case 'driver':
            return const DriverDashboard();
          default:
            return _accessIssue(context, 'Account role is missing or invalid.');
        }
      },
    );
  }

  Widget _accessIssue(BuildContext context, String message) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message),
            TextButton(
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
                if (!context.mounted) return;
                Navigator.of(context)
                    .pushNamedAndRemoveUntil('/', (_) => false);
              },
              child: const Text('Sign Out'),
            ),
          ],
        ),
      ),
    );
  }
}
