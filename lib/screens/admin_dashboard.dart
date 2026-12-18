import 'package:material_ui/material_ui.dart';

import 'driver_applications.dart';
import 'profile_screen.dart';
import 'bookings.dart';
import 'catalog.dart';

class AdminDashboard extends StatelessWidget {
  const AdminDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            tooltip: 'My Profile',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Welcome, Admin',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.fact_check_outlined),
              title: const Text('Driver Applications'),
              subtitle: const Text('Review requests for driver access'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DriverApplicationsScreen(),
                  ),
                );
              },
            ),
          ),
          const MenuTile(
            'Hotels',
            Icons.hotel,
            Catalog('hotels', manage: true),
          ),
          const MenuTile(
            'Vehicles',
            Icons.directions_car,
            Catalog('vehicles', manage: true),
          ),
          const MenuTile(
            'Ride Bookings',
            Icons.receipt_long,
            Bookings('admin'),
          ),
        ],
      ),
    );
  }
}
