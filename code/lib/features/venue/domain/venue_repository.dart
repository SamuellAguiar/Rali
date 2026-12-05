import 'venue.dart';

/// Leitura pública dos espaços (o cliente escolhe onde reservar).
abstract interface class VenueRepository {
  /// Todos os espaços, em ordem alfabética.
  Stream<List<Venue>> watchVenues();

  /// Um espaço; `null` se o id não existir.
  Stream<Venue?> watchVenue(String venueId);
}
