import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

typedef RecordData = Map<String, dynamic>;
typedef Item = QueryDocumentSnapshot<RecordData>;

final store = FirebaseFirestore.instance;

void notice(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class MenuTile extends StatelessWidget {
  const MenuTile(this.title, this.icon, this.page, {super.key});

  final String title;
  final IconData icon;
  final Widget page;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      child: ListTile(
        leading: Icon(icon, color: const Color(0xFF006D77)),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => page)),
      ),
    );
  }
}

class Catalog extends StatelessWidget {
  const Catalog(this.kind, {this.manage = false, super.key});

  final String kind;
  final bool manage;

  bool get isHotel => kind == 'hotels';

  String get itemType => isHotel ? 'hotel' : 'vehicle';

  Future<void> _edit(BuildContext context, [Item? item]) async {
    final formKey = GlobalKey<FormState>();
    String name = item?.data()['name'] as String? ?? '';
    String detail = item?.data()['detail'] as String? ?? '';

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${item == null ? 'Add' : 'Edit'} $itemType'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  maxLength: 70,
                  decoration: InputDecoration(
                    labelText: isHotel ? 'Hotel name' : 'Vehicle name',
                  ),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? 'Enter a name' : null,
                  onChanged: (value) => name = value.trim(),
                ),
                TextFormField(
                  initialValue: detail,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: isHotel ? 'Town and rate' : 'Seats and rate',
                  ),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? 'Enter details' : null,
                  onChanged: (value) => detail = value.trim(),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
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
      ),
    );

    if (save != true || !context.mounted) return;

    try {
      final document = item?.reference ?? store.collection(kind).doc();
      await document.set({'name': name, 'detail': detail});
    } on FirebaseException catch (error) {
      if (context.mounted) {
        notice(context, 'Could not save $itemType (${error.code}).');
      }
    }
  }

  Future<void> _remove(BuildContext context, Item item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Remove ${item['name']}?'),
        content: const Text('Existing booking records will be kept.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await item.reference.delete();
    } on FirebaseException catch (error) {
      if (context.mounted) {
        notice(context, 'Could not remove $itemType (${error.code}).');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(isHotel ? 'Hotels' : 'Vehicles')),
      floatingActionButton: manage
          ? FloatingActionButton(
              tooltip: 'Add $itemType',
              onPressed: () => _edit(context),
              child: const Icon(Icons.add),
            )
          : null,
      body: StreamBuilder<QuerySnapshot<RecordData>>(
        stream: store
            .collection(kind)
            .orderBy('name')
            .snapshots(includeMetadataChanges: true),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Unable to load the list.'));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final results = snapshot.data!;

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 96),
            children: [
              if (results.metadata.isFromCache)
                const Text('Showing cached data. Waiting for the server.'),
              if (results.docs.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('No $kind available.'),
                ),
              for (final item in results.docs)
                Card(
                  color: Colors.white,
                  child: ListTile(
                    leading: Icon(isHotel ? Icons.hotel : Icons.directions_car),
                    title: Text(item['name'] as String),
                    subtitle: Text(item['detail'] as String),
                    onTap: () {
                      if (manage) {
                        _edit(context, item);
                      } else {
                        Navigator.of(context).pop(item);
                      }
                    },
                    trailing: manage
                        ? IconButton(
                            tooltip: 'Remove $itemType',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _remove(context, item),
                          )
                        : const Icon(Icons.chevron_right),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
