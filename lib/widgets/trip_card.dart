import 'package:material_ui/material_ui.dart';

class TripCard extends StatelessWidget {
  const TripCard({
    super.key,
    required this.name,
    required this.destination,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final String name;
  final String destination;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFFD6EFEC),
      elevation: 2,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.location_on)),
        title: Text(
          name,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        subtitle: Text(destination),
        onTap: onOpen,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit, color: Colors.blue),
              tooltip: 'Edit Trip',
              onPressed: onEdit,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete Trip',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
