import 'package:cloud_firestore/cloud_firestore.dart';

class TripRepository {
  TripRepository(String uid)
    : trips = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('trips');

  final CollectionReference<Map<String, dynamic>> trips;

  Future<void> add(Map<String, dynamic> data) async {
    await trips.add(data);
  }

  Future<void> edit(String id, Map<String, dynamic> data) {
    return trips.doc(id).update(data);
  }

  Future<void> remove(String id) {
    return trips.doc(id).delete();
  }
}
