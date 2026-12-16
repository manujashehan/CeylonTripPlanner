import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'widgets/trip_card.dart';
import 'screens/edit_trip_screen.dart';
import 'screens/trip_details_screen.dart';
import 'firebase_options.dart';

// Main Function

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (FirebaseAuth.instance.currentUser == null) {
    await FirebaseAuth.instance.signInAnonymously();
  }

  runApp(const MyApp());
}

// Main Application

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Ceylon Trip Planner',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const DashboardScreen(),
    );
  }
}

// Dashboard Screen

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ceylon Trip Planner'),
        actions: [
          IconButton(
            tooltip: 'Account',
            icon: const Icon(Icons.person_outline),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AccountScreen()),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          Text(
            'Recent Trip',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          const RecentTripCard(),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const MyTripsScreen()),
              );
            },
            icon: const Icon(Icons.luggage_outlined),
            label: const Text('My Trips'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          ),
        ],
      ),
    );
  }
}

class RecentTripCard extends StatelessWidget {
  const RecentTripCard({super.key});

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) {
      return _messageCard('No trips yet');
    }

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      initialData: FirebaseAuth.instance.currentUser,
      builder: (context, authSnapshot) {
        final user = authSnapshot.data;
        if (user == null) {
          return _messageCard('No trips yet');
        }

        final recentTrip = FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('trips')
            .orderBy('createdAt', descending: true)
            .limit(1)
            .snapshots();

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          key: ValueKey(user.uid),
          stream: recentTrip,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _messageCard('Could not load the recent trip');
            }

            if (!snapshot.hasData) {
              return _messageCard('Loading recent trip...');
            }

            final trips = snapshot.data!.docs;
            if (trips.isEmpty) {
              return _messageCard('No trips yet');
            }

            final trip = trips.first.data();
            final name = trip['name'] as String? ?? '';
            final destination = trip['destination'] as String? ?? '';

            return Card(
              child: ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(name),
                subtitle: Text(destination),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TripDetailsScreen(
                        name: name,
                        destination: destination,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget _messageCard(String message) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.calendar_today),
        title: Text(message),
      ),
    );
  }
}
// Trip Model

class Trip {
  final String name;
  final String destination;

  const Trip({required this.name, required this.destination});
}

// My Trips Screen

class MyTripsScreen extends StatefulWidget {
  const MyTripsScreen({super.key});

  @override
  State<MyTripsScreen> createState() => _MyTripsScreenState();
}

class _MyTripsScreenState extends State<MyTripsScreen> {
  // Firebase Firestore Collection

  late final CollectionReference<Map<String, dynamic>> _trips =
      FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser!.uid)
          .collection('trips');

  // Real-time Firestore Stream

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _tripStream = _trips
      .snapshots();

  // Add Trip Function

  Future<void> _addTrip() async {
    final trip = await Navigator.of(context).push<Trip>(
      MaterialPageRoute<Trip>(builder: (_) => const AddTripScreen()),
    );

    if (!mounted || trip == null) return;

    try {
      await _trips.add({
        'name': trip.name,
        'destination': trip.destination,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Trip saved successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } on FirebaseException catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Save failed: ${error.code}\n${error.message}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Edit Trip Function

  Future<void> _editTrip(String tripId, Map<String, dynamic> trip) async {
    final updatedTrip = await Navigator.of(context).push(
      MaterialPageRoute<({String name, String destination})>(
        builder: (_) => EditTripScreen(
          name: trip['name'] as String? ?? '',
          destination: trip['destination'] as String? ?? '',
        ),
      ),
    );

    if (!mounted || updatedTrip == null) return;

    try {
      await _trips.doc(tripId).update({
        'name': updatedTrip.name,
        'destination': updatedTrip.destination,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Trip updated successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } on FirebaseException catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Update failed: ${error.code}\n${error.message}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _deleteTrip(String tripId, String tripName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete trip?'),
        content: Text('Do you want to delete "$tripName"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    try {
      await _trips.doc(tripId).delete();
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Trip deleted')));
    } on FirebaseException catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete trip (${error.code}).')),
      );
    }
  }

  // Display Trips

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Trips')),

      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _tripStream,

        builder: (context, snapshot) {
          // Display the actual Firestore error

          if (snapshot.hasError) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 60,
                    ),

                    const SizedBox(height: 16),

                    const Text(
                      'Could not load trips',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    SelectableText(
                      'Error: ${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red, fontSize: 15),
                    ),
                  ],
                ),
              ),
            );
          }

          // Loading Indicator

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final trips = snapshot.data!.docs;

          // Empty Trip List

          if (trips.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.travel_explore, size: 70, color: Colors.grey),

                  SizedBox(height: 12),

                  Text('No trips yet', style: TextStyle(fontSize: 18)),
                ],
              ),
            );
          }

          // Trip List

          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 90),
            itemCount: trips.length,

            itemBuilder: (context, index) {
              final tripDocument = trips[index];
              final trip = tripDocument.data();

              final name = trip['name'] as String? ?? '';
              final destination = trip['destination'] as String? ?? '';

              return TripCard(
                name: name,
                destination: destination,
                onOpen: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TripDetailsScreen(
                        name: name,
                        destination: destination,
                      ),
                    ),
                  );
                },
                onEdit: () => _editTrip(tripDocument.id, trip),
                onDelete: () => _deleteTrip(
                  tripDocument.id,
                  name.isEmpty ? 'this trip' : name,
                ),
              );
            },
          );
        },
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTrip,
        icon: const Icon(Icons.add),
        label: const Text('Add Trip'),
      ),
    );
  }
}

// Add Trip Screen

class AddTripScreen extends StatefulWidget {
  const AddTripScreen({super.key});

  @override
  State<AddTripScreen> createState() => _AddTripScreenState();
}

class _AddTripScreenState extends State<AddTripScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();

  final _destinationController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _destinationController.dispose();

    super.dispose();
  }

  // Validate and Return Trip

  void _saveTrip() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final trip = Trip(
      name: _nameController.text.trim(),
      destination: _destinationController.text.trim(),
    );

    Navigator.of(context).pop(trip);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Trip')),

      body: Form(
        key: _formKey,

        child: ListView(
          padding: const EdgeInsets.all(16),

          children: [
            TextFormField(
              controller: _nameController,

              decoration: const InputDecoration(
                labelText: 'Trip name',
                prefixIcon: Icon(Icons.travel_explore),
                border: OutlineInputBorder(),
              ),

              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return 'Enter a trip name';
                }

                return null;
              },
            ),

            const SizedBox(height: 16),

            TextFormField(
              controller: _destinationController,

              decoration: const InputDecoration(
                labelText: 'Destination',
                prefixIcon: Icon(Icons.location_on),
                border: OutlineInputBorder(),
              ),

              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return 'Enter a destination';
                }

                return null;
              },
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: _saveTrip,
              icon: const Icon(Icons.save),
              label: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

// Account Screen

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();

    super.dispose();
  }

  // Firebase Registration and Login

  Future<void> _submit({required bool linkGuest}) async {
    final email = _email.text.trim();
    final password = _password.text;

    if (!email.contains('@') || password.isEmpty) {
      setState(() {
        _message = 'Enter a valid email and password.';
      });

      return;
    }

    if (linkGuest && password.length < 6) {
      setState(() {
        _message = 'Password must contain at least 6 characters.';
      });

      return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });

    final auth = FirebaseAuth.instance;

    try {
      if (linkGuest) {
        final guest = auth.currentUser;

        if (guest == null || !guest.isAnonymous) {
          if (mounted) {
            setState(() {
              _message = 'No guest account to link.';
            });
          }

          return;
        }

        final credential = EmailAuthProvider.credential(
          email: email,
          password: password,
        );

        await guest.linkWithCredential(credential);
      } else {
        await auth.signInWithEmailAndPassword(email: email, password: password);
      }

      if (!mounted) return;

      _password.clear();

      setState(() {
        _message = linkGuest
            ? 'Guest account linked.'
            : 'Signed in successfully.';
      });
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() {
          _message = error.message ?? 'Could not complete sign-in.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),

      body: ListView(
        padding: const EdgeInsets.all(20),

        children: [
          const Icon(Icons.account_circle, size: 80, color: Colors.deepPurple),

          const SizedBox(height: 12),

          Text(
            user?.email ?? 'Guest account',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 24),

          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,

            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email),
              border: OutlineInputBorder(),
            ),
          ),

          const SizedBox(height: 16),

          TextField(
            controller: _password,
            obscureText: true,

            decoration: const InputDecoration(
              labelText: 'Password',
              prefixIcon: Icon(Icons.lock),
              border: OutlineInputBorder(),
            ),
          ),

          const SizedBox(height: 20),

          if (_busy) const Center(child: CircularProgressIndicator()),

          if (user?.isAnonymous == true)
            ElevatedButton(
              onPressed: _busy ? null : () => _submit(linkGuest: true),

              child: const Text('Create Account'),
            ),

          const SizedBox(height: 8),

          OutlinedButton(
            onPressed: _busy ? null : () => _submit(linkGuest: false),

            child: const Text('Sign In'),
          ),

          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(_message!, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}
