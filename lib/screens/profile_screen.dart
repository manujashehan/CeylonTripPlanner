import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  // Edit customer details
  Future<void> _editProfile(
    BuildContext context,
    String uid,
    Map<String, dynamic> data,
  ) async {
    final formKey = GlobalKey<FormState>();

    String name = data['name'] ?? '';
    String phone = data['phone'] ?? '';

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(data.isEmpty ? 'Complete Profile' : 'Edit Profile'),

          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Full name
                  TextFormField(
                    initialValue: name,
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    onChanged: (value) {
                      name = value.trim();
                    },
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter your name';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Phone number
                  TextFormField(
                    initialValue: phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                    onChanged: (value) {
                      phone = value.trim();
                    },
                    validator: (value) {
                      if (!RegExp(r'^07[0-9]{8}$')
                          .hasMatch(value?.trim() ?? '')) {
                        return 'Enter a valid mobile number';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),

            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (save != true) return;

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null || user.uid != uid) return;

      final userDoc = FirebaseFirestore.instance.collection('users').doc(uid);

      // Create missing profile
      if (data.isEmpty) {
        await userDoc.set({
          'name': name,
          'email': user.email,
          'phone': phone,
          'role': 'customer',
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        // Update existing profile
        await userDoc.update({'name': name, 'phone': phone});
      }

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
    } on FirebaseException {
      if (!context.mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to update profile')));
    }
  }

  // Logout confirmation
  Future<void> _logout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text('Are you sure you want to logout?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),

            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC3545),
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      await FirebaseAuth.instance.signOut();

      if (!context.mounted) return;

      Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
    } on FirebaseAuthException {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Unable to logout')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Profile')),
        body: const Center(child: Text('Please sign in')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),

      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .snapshots(),

        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Unable to load profile'));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!.data();

          if (data == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.person_outline,
                    size: 80,
                    color: Color(0xFF006D77),
                  ),

                  const SizedBox(height: 16),

                  Text(
                    user.email ?? 'Guest Account',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  const Text('Profile details not found'),

                  const SizedBox(height: 24),
                  const SizedBox(height: 20),

                  // Complete missing profile
                  FilledButton.icon(
                    onPressed: () {
                      _editProfile(context, user.uid, {});
                    },
                    icon: const Icon(Icons.person_add_outlined),
                    label: const Text('Complete Profile'),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      _logout(context);
                    },
                    icon: const Icon(Icons.logout),
                    label: const Text('Logout'),
                  ),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 20),

              // Profile icon
              const CircleAvatar(
                radius: 48,
                backgroundColor: Color(0xFFD6EFEC),
                child: Icon(Icons.person, size: 60, color: Color(0xFF006D77)),
              ),

              const SizedBox(height: 16),

              // Customer name
              Text(
                data['name'] ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF073B44),
                ),
              ),

              const SizedBox(height: 6),

              // Account role
              Text(
                (data['role'] ?? '').toString().toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF006D77),
                ),
              ),

              const SizedBox(height: 28),

              // Account information
              Card(
                color: Colors.white,
                elevation: 1,
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    // Email address
                    ListTile(
                      leading: const Icon(
                        Icons.email_outlined,
                        color: Color(0xFF006D77),
                      ),
                      title: const Text('Email Address'),
                      subtitle: Text(data['email'] ?? ''),
                    ),

                    const Divider(height: 1, indent: 16, endIndent: 16),

                    // Phone number
                    ListTile(
                      leading: const Icon(
                        Icons.phone_outlined,
                        color: Color(0xFF006D77),
                      ),
                      title: const Text('Phone Number'),
                      subtitle: Text(data['phone'] ?? ''),
                    ),

                    const Divider(height: 1, indent: 16, endIndent: 16),

                    // Account type
                    ListTile(
                      leading: const Icon(
                        Icons.badge_outlined,
                        color: Color(0xFF006D77),
                      ),
                      title: const Text('Account Type'),
                      subtitle: Text(data['role'] ?? ''),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Profile buttons
              // Edit profile button
              FilledButton.icon(
                onPressed: () {
                  _editProfile(context, user.uid, data);
                },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit Profile'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Logout button
              OutlinedButton.icon(
                onPressed: () {
                  _logout(context);
                },
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  foregroundColor: const Color(0xFFDC3545),
                  side: const BorderSide(color: Color(0xFFDC3545)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
