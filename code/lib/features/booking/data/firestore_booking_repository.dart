import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/clock.dart';
import '../../../core/constants/booking_rules.dart';
import '../../../core/date_utils.dart';
import '../domain/booking.dart';
import '../domain/booking_failures.dart';
import '../domain/booking_policy.dart';
import '../domain/booking_repository.dart';
import '../domain/court.dart';
import '../domain/court_block.dart';
import '../domain/slot_ref.dart';
import 'firestore_paths.dart';

class _CodeCollision implements Exception {
  const _CodeCollision();
}

class FirestoreBookingRepository implements BookingRepository {
  FirestoreBookingRepository(
    FirebaseFirestore db, {
    required String venueId,
    Clock? clock,
    Random? random,
  }) : _venueId = venueId,
       _paths = FirestorePaths(db, venueId),
       _db = db,
       _now = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  final FirebaseFirestore _db;
  final String _venueId;
  final FirestorePaths _paths;
  final Clock _now;
  final Random _random;

  static const _maxCodeAttempts = 8;

  @override
  Stream<List<Court>> watchCourts({bool onlyActive = true}) {
    return _paths.courts.snapshots().map((snapshot) {
      final courts = snapshot.docs.map(courtFromDoc).toList()
        ..sort((a, b) => a.order.compareTo(b.order));
      return onlyActive ? courts.where((c) => c.active).toList() : courts;
    });
  }

  Query<Map<String, dynamic>> _range(
    CollectionReference<Map<String, dynamic>> collection,
    DateTime from,
    DateTime to,
  ) => collection
      .where('date', isGreaterThanOrEqualTo: dateKey(from))
      .where('date', isLessThanOrEqualTo: dateKey(to));

  @override
  Stream<List<SlotRef>> watchBookedSlots(DateTime from, DateTime to) {
    return _range(_paths.slots, from, to).snapshots().map(
      (s) => [for (final doc in s.docs) slotFromData(doc.data())],
    );
  }

  @override
  Stream<List<CourtBlock>> watchBlocks(DateTime from, DateTime to) {
    return _range(_paths.blocks, from, to).snapshots().map(
      (s) => [for (final doc in s.docs) blockFromData(doc.data())],
    );
  }

  @override
  Future<Booking> createBooking({
    required SlotRef slot,
    required String clientName,
    required String clientPhone,
  }) async {
    final client = BookingPolicy.validateClient(
      name: clientName,
      phone: clientPhone,
    );
    final now = _now();
    if (!BookingPolicy.isWithinOpeningHours(slot)) {
      throw const SlotUnavailable('Esse horário está fora do funcionamento.');
    }
    if (BookingPolicy.isPast(slot, now)) {
      throw const SlotUnavailable('Esse horário já passou.');
    }

    for (var attempt = 0; attempt < _maxCodeAttempts; attempt++) {
      final code = BookingPolicy.generateCode(_random);
      try {
        return await _db.runTransaction((tx) async {
          final venueRef = _paths.venue;
          final courtRef = _paths.courts.doc(slot.courtId);
          final slotRef = _paths.slots.doc(slot.id);
          final blockRef = _paths.blocks.doc(slot.id);
          final bookingRef = _paths.bookings.doc(code);
          final hash = BookingPolicy.codeHash(code);
          // Usa o primeiro bilhete livre do dia; sem nenhum, atingiu o limite.
          final ticketIds = [
            for (var n = 1; n <= BookingRules.maxBookingsPerClientPerDay; n++)
              FirestorePaths.clientDayId(client.phone, slot.date, n),
          ];

          // No Firestore todas as leituras vêm antes das escritas.
          final venueSnap = await tx.get(venueRef);
          final courtSnap = await tx.get(courtRef);
          final slotSnap = await tx.get(slotRef);
          final blockSnap = await tx.get(blockRef);
          final bookingSnap = await tx.get(bookingRef);
          final ticketSnaps = [
            for (final id in ticketIds) await tx.get(_paths.clientDays.doc(id)),
          ];

          if (!venueSnap.exists) {
            throw const SlotUnavailable('Esse espaço não está disponível.');
          }
          if (!courtSnap.exists || !courtFromDoc(courtSnap).active) {
            throw const SlotUnavailable('Essa quadra não está disponível.');
          }
          if (slotSnap.exists || blockSnap.exists) {
            throw const SlotUnavailable();
          }
          if (bookingSnap.exists) throw const _CodeCollision();

          final free = ticketSnaps.indexWhere((t) => !t.exists);
          if (free < 0) throw const DailyLimitReached();

          final court = courtFromDoc(courtSnap);
          final venue = venueFromDoc(venueSnap);
          final ticketId = ticketIds[free];
          tx.set(slotRef, {...slotToMap(slot), 'bookingHash': hash});
          tx.set(bookingRef, {
            ...slotToMap(slot),
            'venueId': _venueId,
            'venueName': venue.name,
            'courtName': court.name,
            'surface': court.surface.name,
            'clientName': client.name,
            'clientPhone': client.phone,
            'status': 'active',
            // Horário do servidor: as regras exigem `request.time`.
            'createdAt': FieldValue.serverTimestamp(),
          });
          tx.set(_paths.clientDays.doc(ticketId), {
            'phone': client.phone,
            'date': dateKey(slot.date),
            'n': free + 1,
            'bookingHash': hash,
          });
          // Documento privado que as regras usam para ligar trava, bilhete e
          // reserva sem expor o código.
          tx.set(_paths.proofs.doc(hash), {
            'token': code,
            'courtId': slot.courtId,
            'date': dateKey(slot.date),
            'hour': slot.hour,
            'phone': client.phone,
            'ticketId': ticketId,
          });

          return Booking(
            code: code,
            slot: slot,
            venueId: _venueId,
            venueName: venue.name,
            courtName: court.name,
            surface: court.surface,
            clientName: client.name,
            clientPhone: client.phone,
            createdAt: now,
          );
        });
      } on _CodeCollision {
        continue;
      }
    }
    throw const SlotUnavailable(
      'Não foi possível gerar o código. Tente novamente.',
    );
  }

  @override
  Future<Booking?> findByCode(String code) async {
    final normalized = BookingPolicy.normalizeCode(code);
    if (normalized == null) return null;
    final doc = await _paths.bookings.doc(normalized).get();
    if (!doc.exists) return null;
    // O código de outro espaço não vale aqui.
    final booking = bookingFromDoc(doc);
    return booking.venueId == _venueId ? booking : null;
  }

  @override
  Future<Booking> cancelBooking(String code) async {
    final normalized = BookingPolicy.normalizeCode(code);
    if (normalized == null) throw const BookingNotFound();

    return _db.runTransaction((tx) async {
      final bookingRef = _paths.bookings.doc(normalized);
      final proofRef = _paths.proofs.doc(BookingPolicy.codeHash(normalized));
      final bookingSnap = await tx.get(bookingRef);
      if (!bookingSnap.exists) throw const BookingNotFound();
      final booking = bookingFromDoc(bookingSnap);
      if (booking.venueId != _venueId) throw const BookingNotFound();
      if (!booking.isActive) throw const AlreadyCancelled();
      // Acha qual dos dois bilhetes do dia tem o hash deste código.
      final hash = BookingPolicy.codeHash(normalized);
      String? ticketId;
      for (var n = 1; n <= BookingRules.maxBookingsPerClientPerDay; n++) {
        final id = FirestorePaths.clientDayId(
          booking.clientPhone,
          booking.slot.date,
          n,
        );
        final ticket = await tx.get(_paths.clientDays.doc(id));
        if (ticket.data()?['bookingHash'] == hash) ticketId = id;
      }
      if (ticketId == null) throw const BookingNotFound();

      tx.update(bookingRef, {
        'status': 'cancelled',
        'cancelledAt': FieldValue.serverTimestamp(),
      });
      // Libera o horário e o bilhete do dia, e apaga a prova.
      tx.delete(_paths.slots.doc(booking.slot.id));
      tx.delete(_paths.clientDays.doc(ticketId));
      tx.delete(proofRef);
      return booking.copyWith(status: BookingStatus.cancelled);
    });
  }
}
