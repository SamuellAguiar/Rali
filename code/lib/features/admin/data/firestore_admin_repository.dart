import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/date_utils.dart';
import '../../booking/data/firestore_paths.dart';
import '../../booking/domain/booking.dart';
import '../../booking/domain/booking_failures.dart';
import '../../booking/domain/booking_repository.dart';
import '../../booking/domain/court.dart';
import '../../booking/domain/slot_ref.dart';
import '../../venue/domain/venue.dart';

class FirestoreAdminRepository implements AdminRepository {
  FirestoreAdminRepository(FirebaseFirestore db, {required String venueId})
    : _db = db,
      _venueId = venueId,
      _paths = FirestorePaths(db, venueId);

  final FirebaseFirestore _db;
  final String _venueId;
  final FirestorePaths _paths;

  @override
  Future<void> setVenuePublished({required bool published}) =>
      _paths.venue.update({'published': published});

  @override
  Future<void> updateVenue({required String name, String address = ''}) async {
    final error = VenueRules.validateName(name);
    if (error != null) throw InvalidBookingData(error);
    final cleanAddress = address.trim();
    if (cleanAddress.length > VenueRules.maxAddressLength) {
      throw const InvalidBookingData(
        'Use no máximo ${VenueRules.maxAddressLength} letras no endereço.',
      );
    }
    await _paths.venue.update({'name': name.trim(), 'address': cleanAddress});
  }

  @override
  Stream<List<Booking>> watchBookings({DateTime? from, DateTime? to}) {
    var query = _paths.bookings.where('venueId', isEqualTo: _venueId);
    // Filtro por dia no servidor (índice venueId + date em firestore.indexes.json).
    if (from != null) {
      query = query.where('date', isGreaterThanOrEqualTo: dateKey(from));
    }
    if (to != null) {
      query = query.where('date', isLessThanOrEqualTo: dateKey(to));
    }
    return query.snapshots().map((snapshot) {
      final list = snapshot.docs.map(bookingFromDoc).toList()
        ..sort((a, b) {
          final byDate = a.slot.date.compareTo(b.slot.date);
          return byDate != 0 ? byDate : a.slot.hour.compareTo(b.slot.hour);
        });
      return list;
    });
  }

  @override
  Future<void> blockSlot(SlotRef slot, {String reason = ''}) {
    return _db.runTransaction((tx) async {
      final slotSnap = await tx.get(_paths.slots.doc(slot.id));
      if (slotSnap.exists) {
        throw const SlotUnavailable(
          'Esse horário já tem uma reserva e não pode ser bloqueado.',
        );
      }
      tx.set(_paths.blocks.doc(slot.id), slotToMap(slot));
      final note = reason.trim();
      final noteRef = _paths.blockNotes.doc(slot.id);
      if (note.isEmpty) {
        tx.delete(noteRef);
      } else {
        tx.set(noteRef, {'reason': note});
      }
    });
  }

  @override
  Stream<Map<String, String>> watchBlockNotes() {
    return _paths.blockNotes.snapshots().map(
      (snapshot) => {
        for (final doc in snapshot.docs)
          doc.id: doc.data()['reason'] as String? ?? '',
      },
    );
  }

  @override
  Future<void> unblockSlot(SlotRef slot) {
    final batch = _db.batch()
      ..delete(_paths.blocks.doc(slot.id))
      ..delete(_paths.blockNotes.doc(slot.id));
    return batch.commit();
  }

  @override
  Future<void> addCourt({
    required String name,
    required CourtSurface surface,
  }) async {
    final cleanName = name.trim();
    final existing = await _paths.courts.get();
    _checkCourtName(cleanName, existing.docs);
    final ids = existing.docs.map((d) => d.id).toSet();
    final nextOrder = existing.docs
        .map((d) => (d.data()['order'] as num?)?.toInt() ?? 0)
        .fold<int>(-1, (a, b) => a > b ? a : b);

    final base = _slug(cleanName);
    var id = base;
    for (var i = 2; ids.contains(id); i++) {
      id = '$base-$i';
    }
    await _paths.courts
        .doc(id)
        .set(
          courtToMap(
            Court(
              id: id,
              name: cleanName,
              surface: surface,
              order: nextOrder + 1,
            ),
          ),
        );
  }

  @override
  Future<void> updateCourt(
    String courtId, {
    required String name,
    required CourtSurface surface,
  }) async {
    final cleanName = name.trim();
    final others = (await _paths.courts.get()).docs.where(
      (d) => d.id != courtId,
    );
    _checkCourtName(cleanName, others);
    await _paths.courts.doc(courtId).update({
      'name': cleanName,
      'surface': surface.name,
    });
  }

  @override
  Future<void> setCourtActive(String courtId, {required bool active}) {
    return _paths.courts.doc(courtId).update({'active': active});
  }

  @override
  Future<void> ensureDefaultCourts() async {
    final existing = await _paths.courts.limit(1).get();
    if (existing.docs.isNotEmpty) return;
    const defaults = [
      ('ouro', 'Ouro', CourtSurface.saibro),
      ('pedra-sabao', 'Pedra-sabão', CourtSurface.rapido),
      ('itacolomi', 'Itacolomi', CourtSurface.grama),
    ];
    final batch = _db.batch();
    for (final (index, (id, name, surface)) in defaults.indexed) {
      batch.set(
        _paths.courts.doc(id),
        courtToMap(Court(id: id, name: name, surface: surface, order: index)),
      );
    }
    await batch.commit();
  }

  static const _maxCourtNameLength = 30;

  /// Nome preenchido, curto e diferente do das outras quadras.
  static void _checkCourtName(
    String name,
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> others,
  ) {
    if (name.isEmpty) {
      throw const InvalidBookingData('Informe o nome da quadra.');
    }
    if (name.length > _maxCourtNameLength) {
      throw const InvalidBookingData(
        'Use no máximo $_maxCourtNameLength letras no nome da quadra.',
      );
    }
    final taken = others.any(
      (d) =>
          (d.data()['name'] as String? ?? '').toLowerCase() ==
          name.toLowerCase(),
    );
    if (taken) {
      throw const InvalidBookingData('Já existe uma quadra com esse nome.');
    }
  }

  /// `Pedra-sabão` -> `pedra-sabao`: só letras minúsculas, dígitos e hífen
  /// (o id entra no id dos horários, que usa `_` como separador).
  static String _slug(String name) {
    const from = 'áàâãäéèêëíìîïóòôõöúùûüç';
    const to = 'aaaaaeeeeiiiiooooouuuuc';
    final lower = name.toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      final i = from.indexOf(ch);
      buffer.write(i >= 0 ? to[i] : ch);
    }
    final slug = buffer
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isEmpty ? 'quadra' : slug;
  }
}
