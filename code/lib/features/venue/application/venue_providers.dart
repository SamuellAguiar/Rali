import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../booking/application/booking_providers.dart';
import '../data/firestore_venue_repository.dart';
import '../domain/venue.dart';
import '../domain/venue_repository.dart';

final venueRepositoryProvider = Provider<VenueRepository>(
  (ref) => FirestoreVenueRepository(ref.watch(firestoreProvider)),
);

/// Todos os espaços, para o cliente escolher.
final venuesProvider = StreamProvider.autoDispose<List<Venue>>(
  (ref) => ref.watch(venueRepositoryProvider).watchVenues(),
);

/// O espaço em uso na tela (do cliente ou do proprietário).
final currentVenueProvider = StreamProvider.autoDispose<Venue?>(
  (ref) => ref.watch(venueRepositoryProvider).watchVenue(requireVenueId(ref)),
);

/// Um espaço pelo id, para quem está fora de um `VenueScope`.
final venueByIdProvider = StreamProvider.autoDispose.family<Venue?, String>(
  (ref, id) => ref.watch(venueRepositoryProvider).watchVenue(id),
);
