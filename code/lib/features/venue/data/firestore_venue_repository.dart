import 'package:cloud_firestore/cloud_firestore.dart';

import '../../booking/data/firestore_paths.dart';
import '../domain/venue.dart';
import '../domain/venue_repository.dart';

class FirestoreVenueRepository implements VenueRepository {
  FirestoreVenueRepository(this._db);

  final FirebaseFirestore _db;

  @override
  Stream<List<Venue>> watchVenues() {
    // Só os publicados (as regras também recusam a consulta sem este filtro).
    return FirestorePaths.venuesOf(_db)
        .where('published', isEqualTo: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map(venueFromDoc).toList()
            ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            ),
        );
  }

  @override
  Stream<Venue?> watchVenue(String venueId) {
    return FirestorePaths.venuesOf(_db)
        .doc(venueId)
        .snapshots()
        .map((doc) => doc.exists ? venueFromDoc(doc) : null);
  }
}
