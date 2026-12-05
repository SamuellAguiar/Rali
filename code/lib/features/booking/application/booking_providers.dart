import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../../core/constants/booking_rules.dart';
import '../../../core/date_utils.dart';
import '../data/firestore_booking_repository.dart';
import '../domain/availability.dart';
import '../domain/booking.dart';
import '../domain/booking_repository.dart';
import '../domain/court.dart';

final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

/// Espaço em uso, definido pelo `VenueScope` da rota.
class VenueIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? venueId) => state = venueId;
}

final venueIdProvider = NotifierProvider<VenueIdNotifier, String?>(
  VenueIdNotifier.new,
);

/// Id do espaço em uso; só vale dentro de um `VenueScope`.
String requireVenueId(Ref ref) {
  final id = ref.watch(venueIdProvider);
  if (id == null) {
    throw StateError('Nenhum espaço selecionado (faltou o VenueScope).');
  }
  return id;
}

final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => FirestoreBookingRepository(
    ref.watch(firestoreProvider),
    venueId: requireVenueId(ref),
    clock: ref.watch(clockProvider),
  ),
);

/// Hoje (só a data). Fixo durante a sessão.
final todayProvider = Provider<DateTime>(
  (ref) => dateOnly(ref.watch(clockProvider)()),
);

/// Os dias que aparecem para reserva: hoje e os próximos 6.
final bookableDaysProvider = Provider<List<DateTime>>((ref) {
  final today = ref.watch(todayProvider);
  return [
    for (var i = 0; i < BookingRules.daysAhead; i++)
      today.add(Duration(days: i)),
  ];
});

/// Quadras ativas, para o cliente.
final courtsProvider = StreamProvider.autoDispose<List<Court>>(
  (ref) => ref.watch(bookingRepositoryProvider).watchCourts(),
);

/// Todas as quadras (inclusive desativadas), para o proprietário.
final allCourtsProvider = StreamProvider.autoDispose<List<Court>>(
  (ref) => ref.watch(bookingRepositoryProvider).watchCourts(onlyActive: false),
);

/// Disponibilidade dos dias reserváveis (reservas + bloqueios).
final availabilityProvider = Provider.autoDispose<AsyncValue<Availability>>((
  ref,
) {
  final days = ref.watch(bookableDaysProvider);

  final booked = ref.watch(
    _bookedSlotsProvider((from: days.first, to: days.last)),
  );
  final blocks = ref.watch(_blocksProvider((from: days.first, to: days.last)));

  if (booked.hasError) {
    return AsyncError(booked.error!, booked.stackTrace ?? StackTrace.empty);
  }
  if (blocks.hasError) {
    return AsyncError(blocks.error!, blocks.stackTrace ?? StackTrace.empty);
  }
  if (!booked.hasValue || !blocks.hasValue) return const AsyncLoading();
  return AsyncData(
    Availability(booked: booked.requireValue, blocks: blocks.requireValue),
  );
});

typedef _Range = ({DateTime from, DateTime to});

final _bookedSlotsProvider = StreamProvider.autoDispose.family((
  ref,
  _Range range,
) {
  return ref
      .watch(bookingRepositoryProvider)
      .watchBookedSlots(range.from, range.to);
});

final _blocksProvider = StreamProvider.autoDispose.family((ref, _Range range) {
  return ref.watch(bookingRepositoryProvider).watchBlocks(range.from, range.to);
});

/// Busca uma reserva pelo código (consulta e ingresso).
final bookingByCodeProvider = FutureProvider.autoDispose
    .family<Booking?, String>(
      (ref, code) => ref.watch(bookingRepositoryProvider).findByCode(code),
    );
