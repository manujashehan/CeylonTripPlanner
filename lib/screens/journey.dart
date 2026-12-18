import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

LatLng _toLatLng(GeoPoint point) {
  return LatLng(point.latitude, point.longitude);
}

Future<bool> _canUseLocation() async {
  if (!await Geolocator.isLocationServiceEnabled()) return false;

  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }

  return permission == LocationPermission.whileInUse ||
      permission == LocationPermission.always;
}

class PinScreen extends StatefulWidget {
  const PinScreen(this.initial, {this.allowCurrentLocation = false, super.key});

  final GeoPoint? initial;
  final bool allowCurrentLocation;

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  late LatLng _pin = _toLatLng(
    widget.initial ?? const GeoPoint(6.9271, 79.8612),
  );
  late bool _picked = widget.initial != null;
  bool _locating = false;
  int _mapVersion = 0;
  int _manualSelections = 0;

  @override
  void initState() {
    super.initState();
    if (widget.allowCurrentLocation && widget.initial == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_picked) _useCurrentLocation();
      });
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _useCurrentLocation() async {
    if (_locating) return;
    final selectionsAtStart = _manualSelections;
    setState(() => _locating = true);

    try {
      if (!await _canUseLocation()) {
        _showMessage('Enable location and allow access, or tap the map.');
        return;
      }
      if (!mounted) return;

      final position = await Geolocator.getCurrentPosition().timeout(
        const Duration(seconds: 15),
      );

      if (!mounted || selectionsAtStart != _manualSelections) return;

      setState(() {
        _pin = LatLng(position.latitude, position.longitude);
        _picked = true;
        _mapVersion++;
      });
    } catch (_) {
      _showMessage('Could not get your location. Tap the map to pick a pin.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tap to place a pin')),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              key: ValueKey(_mapVersion),
              options: MapOptions(
                initialCenter: _pin,
                initialZoom: 13,
                onTap: (_, point) {
                  setState(() {
                    _manualSelections++;
                    _pin = point;
                    _picked = true;
                  });
                },
              ),
              children: [
                const _MapTiles(),
                if (_picked)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _pin,
                        width: 44,
                        height: 44,
                        alignment: Alignment.topCenter,
                        child: const Icon(
                          Icons.location_on,
                          size: 42,
                          color: Colors.red,
                        ),
                      ),
                    ],
                  ),
                const _MapAttribution(),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.allowCurrentLocation)
                    TextButton.icon(
                      onPressed: _locating ? null : _useCurrentLocation,
                      icon: const Icon(Icons.my_location),
                      label: Text(
                        _locating
                            ? 'Finding your location…'
                            : 'Use my current location',
                      ),
                    ),
                  FilledButton(
                    onPressed: !_picked
                        ? null
                        : () =>
                              Navigator.of(context)
                                  .pop(GeoPoint(_pin.latitude, _pin.longitude)),
                    child: const Text('Use this pin'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Journey extends StatefulWidget {
  const Journey(this.bookingId, {required this.isDriver, super.key});

  final String bookingId;
  final bool isDriver;

  @override
  State<Journey> createState() => _JourneyState();
}

class _JourneyState extends State<Journey> with WidgetsBindingObserver {
  late final _booking = FirebaseFirestore.instance
      .collection('bookings')
      .doc(widget.bookingId);

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _rideUpdates;
  StreamSubscription<Position>? _gps;
  Map<String, dynamic>? _ride;
  String? _error;

  bool _starting = false;
  bool _sending = false;
  bool _foreground = true;
  bool _autoStartAttempted = false;

  bool get _rideIsActive {
    final ride = _ride;
    return ride != null &&
        ['accepted', 'arrived', 'started'].contains(ride['status']) &&
        ride['origin'] is GeoPoint &&
        ride['target'] is GeoPoint;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _rideUpdates = _booking.snapshots().listen(
      _onRideUpdate,
      onError: (Object error) {
        if (!mounted) return;
        _stopSharing();
        setState(() => _error = 'Unable to open this ride.');
      },
    );
  }

  void _onRideUpdate(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (!mounted) return;

    setState(() {
      _ride = snapshot.data();
      _error = snapshot.exists ? null : 'Booking not found.';
    });

    if (!_rideIsActive) {
      _stopSharing();
      return;
    }

    if (widget.isDriver && _foreground && !_autoStartAttempted) {
      _autoStartAttempted = true;
      unawaited(_startSharing());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _stopSharing();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _rideUpdates?.cancel();
    _gps?.cancel();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _startSharing() async {
    if (!widget.isDriver ||
        !_foreground ||
        !_rideIsActive ||
        _starting ||
        _gps != null) {
      return;
    }

    setState(() => _starting = true);

    try {
      if (!await _canUseLocation()) {
        _showMessage(
          'Enable location and allow access to share your position.',
        );
        return;
      }

      if (!mounted || !_foreground || !_rideIsActive) return;

      _gps =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            ),
          ).listen(
            _sendPosition,
            onError: (Object error) {
              _stopSharing();
              _showMessage(
                'GPS unavailable. Try starting location sharing again.',
              );
            },
          );

      // Send the first fix even when the driver is stationary.
      try {
        final position = await Geolocator.getCurrentPosition().timeout(
          const Duration(seconds: 15),
        );
        if (mounted) await _sendPosition(position);
      } on TimeoutException {
        // The position stream can still deliver a fix later.
      }
    } catch (_) {
      _stopSharing();
      _showMessage('Unable to start location sharing.');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _stopSharing() {
    final subscription = _gps;
    if (subscription == null) return;

    _gps = null;
    unawaited(subscription.cancel());
    if (mounted) setState(() {});
  }

  Future<void> _sendPosition(Position position) async {
    if (!mounted ||
        !_foreground ||
        !_rideIsActive ||
        _gps == null ||
        _sending) {
      return;
    }

    _sending = true;
    try {
      await _booking.update({
        'position': GeoPoint(position.latitude, position.longitude),
        'seen': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      if (!mounted) return;
      _stopSharing();
      _showMessage('Location sharing stopped (${error.code}).');
    } finally {
      _sending = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ride = _ride;
    final started = ride?['status'] == 'started';
    final target = ride?[started ? 'target' : 'origin'];
    final position = ride?['position'];
    final seen = ride?['seen'];
    final sharing = _gps != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Live Ride Map')),
      body: _error != null
          ? Center(child: Text(_error!))
          : ride == null
          ? const Center(child: CircularProgressIndicator())
          : !_rideIsActive || target is! GeoPoint
          ? const Center(
              child: Text('This ride is inactive or has no map pins.'),
            )
          : Column(
              children: [
                Expanded(
                  child: _LiveMap(
                    key: ValueKey('$started-${position is GeoPoint}'),
                    target: target,
                    driver: position is GeoPoint ? position : null,
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${started ? 'Destination' : 'Pickup'}: '
                          '${ride[started ? 'destination' : 'pickup']}',
                        ),
                        Text(
                          seen is Timestamp
                              ? 'Last GPS update: '
                                    '${seen.toDate().toLocal().toString().split('.').first}'
                              : 'Waiting for driver location',
                        ),
                        if (widget.isDriver)
                          FilledButton(
                            onPressed: sharing
                                ? _stopSharing
                                : _starting
                                ? null
                                : _startSharing,
                            child: Text(
                              sharing
                                  ? 'Stop sharing'
                                  : _starting
                                  ? 'Starting GPS…'
                                  : 'Start sharing',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _LiveMap extends StatelessWidget {
  const _LiveMap({required this.target, required this.driver, super.key});

  final GeoPoint target;
  final GeoPoint? driver;

  @override
  Widget build(BuildContext context) {
    final targetPoint = _toLatLng(target);
    final driverLocation = driver;
    final driverPoint = driverLocation == null
        ? null
        : _toLatLng(driverLocation);

    return FlutterMap(
      options: MapOptions(
        initialCenter: targetPoint,
        initialZoom: 13,
        initialCameraFit: driverPoint == null || driverPoint == targetPoint
            ? null
            : CameraFit.coordinates(
                coordinates: [targetPoint, driverPoint],
                padding: const EdgeInsets.all(48),
                maxZoom: 16,
              ),
      ),
      children: [
        const _MapTiles(),
        MarkerLayer(
          markers: [
            Marker(
              point: targetPoint,
              width: 44,
              height: 44,
              alignment: Alignment.topCenter,
              child: const Icon(Icons.location_on, size: 42, color: Colors.red),
            ),
            if (driverPoint != null)
              Marker(
                point: driverPoint,
                width: 40,
                height: 40,
                child: const CircleAvatar(
                  backgroundColor: Color(0xFF006D77),
                  child: Icon(Icons.directions_car, color: Colors.white),
                ),
              ),
          ],
        ),
        const _MapAttribution(),
      ],
    );
  }
}

class _MapTiles extends StatelessWidget {
  const _MapTiles();

  @override
  Widget build(BuildContext context) {
    return TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'com.example.ceylon_trip_planner',
    );
  }
}

class _MapAttribution extends StatelessWidget {
  const _MapAttribution();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.bottomRight,
      child: ColoredBox(
        color: Colors.white,
        child: Text(' © OpenStreetMap contributors '),
      ),
    );
  }
}
