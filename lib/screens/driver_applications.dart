import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

class DriverApplications {
  static final _db = FirebaseFirestore.instance;

  static Future<void> submit(User user) async {
    final profile = _db.collection('users').doc(user.uid);
    final application = _db.collection('driverApplications').doc(user.uid);

    await _db.runTransaction((transaction) async {
      final userData = (await transaction.get(profile)).data();
      final existing = await transaction.get(application);

      if (userData?['role'] != 'customer') {
        throw StateError('Create or complete a Customer account first.');
      }

      if (existing.exists) {
        throw StateError('You already submitted a driver application.');
      }

      transaction.set(application, {'status': 'pending'});
    });
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> pending() {
    return _db
        .collection('driverApplications')
        .where('status', isEqualTo: 'pending')
        .snapshots();
  }

  static Future<void> approve(String uid) async {
    final profile = _db.collection('users').doc(uid);
    final application = _db.collection('driverApplications').doc(uid);

    await _db.runTransaction((transaction) async {
      final profileData = (await transaction.get(profile)).data();
      final applicationData = (await transaction.get(application)).data();

      if (profileData?['role'] != 'customer' ||
          applicationData?['status'] != 'pending') {
        throw StateError('This application is no longer pending.');
      }

      transaction.update(profile, {'role': 'driver'});
      transaction.update(application, {'status': 'approved'});
    });
  }
}

class DriverApplicationsScreen extends StatelessWidget {
  const DriverApplicationsScreen({super.key});

  Future<void> _review(BuildContext context, String uid) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Approve driver access?'),
        content: Text(
          'Confirm that you verified this applicant.\n\nAccount UID: $uid',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    if (approved != true || !context.mounted) return;

    try {
      await DriverApplications.approve(uid);
      if (!context.mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Driver access approved.')));
    } on FirebaseException {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to approve. Check your connection and access.'),
        ),
      );
    } on StateError catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Driver Applications')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: DriverApplications.pending(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Unable to load applications.'));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final applications = snapshot.data!.docs;
          if (applications.isEmpty) {
            return const Center(child: Text('No pending applications.'));
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final application in applications)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.directions_car_outlined),
                    title: const Text('Driver application'),
                    subtitle: Text(application.id),
                    trailing: TextButton(
                      onPressed: () => _review(context, application.id),
                      child: const Text('Review'),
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
