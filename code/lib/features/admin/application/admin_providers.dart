import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../booking/application/booking_providers.dart';
import '../../booking/domain/booking.dart';
import '../../booking/domain/booking_repository.dart';
import '../data/firestore_admin_repository.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => FirestoreAdminRepository(
    ref.watch(firestoreProvider),
    venueId: requireVenueId(ref),
  ),
);

/// Motivos dos bloqueios (só o proprietário os lê), por id do horário.
final adminBlockNotesProvider = StreamProvider.autoDispose<Map<String, String>>(
  (ref) => ref.watch(adminRepositoryProvider).watchBlockNotes(),
);

/// Reservas dos dias de [from] a [to] (inclusive), em ordem de data e hora. É o
/// que o painel do dia usa: só a semana reservável, não o histórico inteiro.
final adminBookingsInRangeProvider = StreamProvider.autoDispose
    .family<List<Booking>, ({DateTime from, DateTime to})>(
      (ref, range) => ref
          .watch(adminRepositoryProvider)
          .watchBookings(from: range.from, to: range.to),
    );

/// Todas as reservas (ativas e canceladas), em ordem de data e hora.
final adminBookingsProvider = StreamProvider.autoDispose<List<Booking>>(
  (ref) => ref.watch(adminRepositoryProvider).watchBookings(),
);
