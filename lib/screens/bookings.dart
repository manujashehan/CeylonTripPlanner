import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'journey.dart';

class NewBooking extends StatefulWidget {
  const NewBooking({super.key});

  @override
  State<NewBooking> createState() => _NewBookingState();
}

class _NewBookingState extends State<NewBooking> {
  final _pickupController = TextEditingController();
  final _destinationController = TextEditingController();
  final _geocoding = geo.Geocoding();

  Item? _hotel;
  Item? _vehicle;
  GeoPoint? _pickupPin;
  GeoPoint? _destinationPin;
  bool _busy = false;
  bool _lookingUpAddress = false;

  bool get _formLocked => _busy || _lookingUpAddress;

  @override
  void dispose() {
    _pickupController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  Future<void> _pickPin({required bool isPickup}) async {
    if (_formLocked) return;

    final initial = isPickup ? _pickupPin : (_destinationPin ?? _pickupPin);
    final point = await Navigator.of(context).push<GeoPoint>(
      MaterialPageRoute<GeoPoint>(
        builder: (_) => PinScreen(initial, allowCurrentLocation: isPickup),
      ),
    );

    if (!mounted || point == null) return;

    final controller = isPickup ? _pickupController : _destinationController;

    setState(() {
      if (isPickup) {
        _pickupPin = point;
      } else {
        _destinationPin = point;
      }
      controller.clear();
      _lookingUpAddress = true;
    });

    try {
      final places = await _geocoding
          .placemarkFromCoordinates(point.latitude, point.longitude)
          .timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (places.isNotEmpty) {
        final place = places.first;
        final parts = <String>{
          for (final part in [
            place.street,
            place.subLocality,
            place.locality,
            place.subAdministrativeArea,
          ])
            if (part != null && part.trim().isNotEmpty) part.trim(),
        };

        final address = parts.join(', ');
        if (address.isNotEmpty) {
          controller.text = String.fromCharCodes(address.runes.take(100));
          return;
        }
      }

      notice(context, 'Pin saved. Enter the address manually.');
    } catch (_) {
      if (mounted) {
        notice(context, 'Pin saved. Enter the address manually.');
      }
    } finally {
      if (mounted) setState(() => _lookingUpAddress = false);
    }
  }

  Future<void> _choose(String kind) async {
    if (_formLocked) return;

    final item = await Navigator.of(context)
        .push<Item>(MaterialPageRoute<Item>(builder: (_) => Catalog(kind)));

    if (!mounted || item == null) return;

    setState(() {
      if (kind == 'hotels') {
        _hotel = item;
      } else {
        _vehicle = item;
      }
    });
  }

  Future<void> _submit() async {
    if (_formLocked) return;

    final user = FirebaseAuth.instance.currentUser;
    final vehicle = _vehicle;
    final hotel = _hotel;
    final pickup = _pickupController.text.trim();
    final destination = _destinationController.text.trim();
    final pickupPin = _pickupPin;
    final destinationPin = _destinationPin;

    if (user == null) {
      notice(context, 'Please sign in again.');
      return;
    }

    if (pickupPin == null || destinationPin == null) {
      notice(context, 'Mark both pickup and destination on the map.');
      return;
    }

    if (pickup.isEmpty || destination.isEmpty || vehicle == null) {
      notice(context, 'Enter a pickup address, destination and vehicle.');
      return;
    }

    setState(() => _busy = true);

    try {
      final booking = store.collection('bookings').doc();

      await store.runTransaction((transaction) async {
        final selectedVehicle = await transaction.get(vehicle.reference);
        final selectedHotel = hotel == null
            ? null
            : await transaction.get(hotel.reference);

        if (!selectedVehicle.exists || selectedHotel?.exists == false) {
          throw StateError('Selected item is no longer available.');
        }

        transaction.set(booking, {
          'customer': user.uid,
          'driver': '',
          'status': 'requested',
          'pickup': pickup,
          'destination': destination,
          'origin': pickupPin,
          'target': destinationPin,
          'vehicleId': vehicle.id,
          'vehicle': selectedVehicle.data()!['name'],
          'hotelId': hotel?.id ?? '',
          'hotel': selectedHotel?.data()?['name'] ?? '',
          'createdAt': FieldValue.serverTimestamp(),
        });
      });

      if (mounted) Navigator.of(context).pop();
    } on StateError {
      if (mounted) {
        notice(context, 'An item was removed. Choose an available item.');
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        notice(context, 'Could not request ride (${error.code}).');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Request a ride')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _pickupController,
            enabled: !_formLocked,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Pickup address'),
          ),
          TextField(
            controller: _destinationController,
            enabled: !_formLocked,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Destination'),
          ),
          OutlinedButton.icon(
            onPressed: _formLocked ? null : () => _pickPin(isPickup: true),
            icon: Icon(
              _pickupPin == null ? Icons.location_on_outlined : Icons.check,
            ),
            label: Text(
              _pickupPin == null ? 'Mark pickup' : 'Change pickup pin',
            ),
          ),
          OutlinedButton.icon(
            onPressed: _formLocked ? null : () => _pickPin(isPickup: false),
            icon: Icon(
              _destinationPin == null
                  ? Icons.location_on_outlined
                  : Icons.check,
            ),
            label: Text(
              _destinationPin == null
                  ? 'Mark destination'
                  : 'Change destination pin',
            ),
          ),
          if (_lookingUpAddress)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Finding the address…'),
            ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.directions_car),
              title: Text(_vehicle?.data()['name'] ?? 'Choose vehicle'),
              subtitle: Text(_vehicle?.data()['detail'] ?? 'Required'),
              onTap: _formLocked ? null : () => _choose('vehicles'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.hotel),
              title: Text(_hotel?.data()['name'] ?? 'Choose hotel'),
              subtitle: Text(_hotel?.data()['detail'] ?? 'Optional preference'),
              onTap: _formLocked ? null : () => _choose('hotels'),
              trailing: _hotel == null
                  ? null
                  : IconButton(
                      tooltip: 'Clear hotel',
                      icon: const Icon(Icons.close),
                      onPressed: _formLocked
                          ? null
                          : () => setState(() => _hotel = null),
                    ),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _formLocked ? null : _submit,
            child: Text(_busy ? 'Sending…' : 'Request ride'),
          ),
        ],
      ),
    );
  }
}

class Bookings extends StatelessWidget {
  const Bookings(this.role, {super.key});

  final String role;

  Future<void> _changeStatus(
    BuildContext context,
    Item booking,
    String next,
  ) async {
    final patch = <String, dynamic>{'status': next};

    try {
      if (next == 'assigned') {
        final drivers = await store
            .collection('users')
            .where('role', isEqualTo: 'driver')
            .get();

        if (!context.mounted) return;

        if (drivers.docs.isEmpty) {
          notice(context, 'No approved drivers available.');
          return;
        }

        final driverId = await showDialog<String>(
          context: context,
          builder: (dialogContext) => SimpleDialog(
            title: const Text('Choose driver'),
            children: [
              for (final driver in drivers.docs)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(dialogContext, driver.id),
                  child: Text("${driver['name']} • ${driver['email']}"),
                ),
            ],
          ),
        );

        if (driverId == null) return;
        patch['driver'] = driverId;
      }

      if (next == 'requested') {
        patch['driver'] = '';
      }

      if (next == 'cancelled' || next == 'completed') {
        patch['position'] = FieldValue.delete();
        patch['seen'] = FieldValue.delete();
      }

      await store.runTransaction((transaction) async {
        final current = await transaction.get(booking.reference);
        final data = current.data();

        if (data == null ||
            data['status'] != booking['status'] ||
            data['driver'] != booking['driver']) {
          throw StateError('The booking has changed.');
        }

        transaction.update(booking.reference, patch);
      });
    } on StateError {
      if (context.mounted) {
        notice(context, 'The booking changed. Check its latest status.');
      }
    } on FirebaseException catch (error) {
      if (context.mounted) {
        notice(context, 'Could not update booking (${error.code}).');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ride bookings')),
        body: const Center(child: Text('Please sign in again.')),
      );
    }

    final allBookings = store.collection('bookings');
    final query = role == 'admin'
        ? allBookings
        : allBookings.where(role, isEqualTo: user.uid);

    return Scaffold(
      appBar: AppBar(title: const Text('Ride bookings')),
      body: StreamBuilder<QuerySnapshot<RecordData>>(
        stream: query.snapshots(includeMetadataChanges: true),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Unable to load bookings.'));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final results = snapshot.data!;
          final rows = results.docs.toList()
            ..sort((a, b) {
              final aTime = (a['createdAt'] as Timestamp?)?.seconds ?? 0;
              final bTime = (b['createdAt'] as Timestamp?)?.seconds ?? 0;
              return bTime.compareTo(aTime);
            });

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (role == 'customer')
                FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('New booking'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const NewBooking()),
                  ),
                ),
              if (results.metadata.isFromCache)
                const Text('Showing cached bookings. Waiting for the server.'),
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No rides yet.'),
                ),
              for (final row in rows) _rideCard(context, row),
            ],
          );
        },
      ),
    );
  }

  Widget _rideCard(BuildContext context, Item row) {
    final data = row.data();
    final status = data['status'] as String;
    final isDriver = role == 'driver';
    final isCustomer = role == 'customer';
    final canOpenMap =
        (isDriver || isCustomer) &&
        ['accepted', 'arrived', 'started'].contains(status) &&
        data['origin'] is GeoPoint &&
        data['target'] is GeoPoint;

    Widget action(String label, String next) {
      return TextButton(
        onPressed: () => _changeStatus(context, row, next),
        child: Text(label),
      );
    }

    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              status.toUpperCase(),
              style: const TextStyle(
                color: Color(0xFF006D77),
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text("Pickup: ${data['pickup']}"),
            if (!isDriver || ['started', 'completed'].contains(status))
              Text("Destination: ${data['destination']}"),
            Text("Vehicle: ${data['vehicle']}"),
            if (data['hotel'] != null && data['hotel'] != '')
              Text("Hotel preference: ${data['hotel']}"),
            Wrap(
              children: [
                if (canOpenMap)
                  TextButton.icon(
                    icon: const Icon(Icons.map_outlined),
                    label: Text(isDriver ? 'Share location' : 'Track driver'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => Journey(row.id, isDriver: isDriver),
                      ),
                    ),
                  ),
                if (role == 'admin' && status == 'requested')
                  action('Assign driver', 'assigned'),
                if (isDriver && status == 'assigned') ...[
                  action('Accept', 'accepted'),
                  action('Reject', 'requested'),
                ],
                if (isDriver && status == 'accepted')
                  action('Arrived', 'arrived'),
                if (isCustomer && status == 'arrived')
                  action('Confirm pickup', 'started'),
                if (isDriver && status == 'started')
                  action('Finish trip', 'completed'),
                if (isCustomer &&
                    [
                      'requested',
                      'assigned',
                      'accepted',
                      'arrived',
                    ].contains(status))
                  action('Cancel', 'cancelled'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
