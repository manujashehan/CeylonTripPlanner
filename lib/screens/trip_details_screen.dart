import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

class TripDetailsScreen extends StatefulWidget {
  const TripDetailsScreen({
    super.key,
    required this.name,
    required this.destination,
  });

  final String name;
  final String destination;

  @override
  State<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends State<TripDetailsScreen> {
  bool _checking = false;
  String? _result;

  Future<void> _checkTrip() async {
    setState(() {
      _checking = true;
      _result = null;
    });

    try {
      final response = await http
          .post(
        Uri.parse(
          const String.fromEnvironment(
            'TRIP_CHECK_URL',
            defaultValue: 'http://10.0.2.2:8080/trip-check',
          ),
        ),
        headers: {'Content-Type': 'application/json; charset=utf-8'},
        body: jsonEncode({
          'name': widget.name,
          'destination': widget.destination,
        }),
      )
          .timeout(const Duration(seconds: 8));

      final body = jsonDecode(response.body);
      final message = body is Map<String, dynamic> && body['message'] is String
          ? body['message'] as String
          : 'No message returned by the API.';

      if (!mounted) return;

      setState(() {
        _result = 'HTTP ${response.statusCode} — $message';
      });
    } on TimeoutException {
      if (!mounted) return;

      setState(() {
        _result = 'The API took too long to respond. Try again.';
      });
    } on http.ClientException {
      if (!mounted) return;

      setState(() {
        _result = 'Could not connect to the Trip Check API.';
      });
    } on FormatException {
      if (!mounted) return;

      setState(() {
        _result = 'The API returned an invalid response.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _checking = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final result = _result;

    return Scaffold(
      appBar: AppBar(title: const Text('Trip Details')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          Text(
            widget.name,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: const Color(0xFFD6EFEC),
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: const Icon(Icons.location_on_outlined),
              ),
              title: const Text('Destination'),
              subtitle: Text(widget.destination),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _checking ? null : _checkTrip,
            icon: const Icon(Icons.fact_check_outlined),
            label: Text(_checking ? 'Checking...' : 'Check Trip'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          ),
          if (result != null) ...[
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(result),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
