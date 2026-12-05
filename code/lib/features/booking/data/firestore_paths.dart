import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/date_utils.dart';
import '../../venue/domain/venue.dart';
import '../domain/booking.dart';
import '../domain/court.dart';
import '../domain/court_block.dart';
import '../domain/slot_ref.dart';

/// Coleções e conversões do Firestore.
///
/// - `venues/{venueId}`: o espaço (nome, endereço e dono).
/// - `venues/{venueId}/courts/{id}`: quadras do espaço.
/// - `venues/{venueId}/slots/{courtId_data_hora}`: trava do horário, existe
///   enquanto a reserva está ativa. É pública e guarda só o SHA-256 do código
///   (`bookingHash`).
/// - `venues/{venueId}/blocks/{courtId_data_hora}`: bloqueios do proprietário
///   (públicos, sem texto livre).
/// - `venues/{venueId}/blockNotes/{courtId_data_hora}`: o motivo do bloqueio,
///   só do proprietário.
/// - `venues/{venueId}/clientDays/{telefone_data_n}`: um bilhete por reserva
///   ativa do cliente no dia, com `n` 1 ou 2 (limite de 2 reservas).
/// - `venues/{venueId}/proofs/{hash}`: documento privado com o código, usado
///   pelas regras para ligar trava, bilhete e reserva.
/// - `bookings/{code}`: reservas de todos os espaços (com `venueId`, nome e
///   telefone). O id é o código; só o dono do espaço lista.
/// - `admins/{uid}`: ligação do proprietário ao seu espaço (`venueId`).
class FirestorePaths {
  FirestorePaths(this.db, this.venueId);

  final FirebaseFirestore db;
  final String venueId;

  static CollectionReference<Map<String, dynamic>> venuesOf(
    FirebaseFirestore db,
  ) => db.collection('venues');

  static CollectionReference<Map<String, dynamic>> adminsOf(
    FirebaseFirestore db,
  ) => db.collection('admins');

  DocumentReference<Map<String, dynamic>> get venue =>
      venuesOf(db).doc(venueId);

  CollectionReference<Map<String, dynamic>> get courts =>
      venue.collection('courts');
  CollectionReference<Map<String, dynamic>> get slots =>
      venue.collection('slots');
  CollectionReference<Map<String, dynamic>> get blocks =>
      venue.collection('blocks');
  CollectionReference<Map<String, dynamic>> get clientDays =>
      venue.collection('clientDays');
  CollectionReference<Map<String, dynamic>> get blockNotes =>
      venue.collection('blockNotes');
  CollectionReference<Map<String, dynamic>> get proofs =>
      venue.collection('proofs');
  CollectionReference<Map<String, dynamic>> get bookings =>
      db.collection('bookings');

  /// Id do bilhete diário: `31988123401_20261103_1` ou `_2`.
  static String clientDayId(String phone, DateTime date, int n) =>
      '${phone}_${dateKey(date).replaceAll('-', '')}_$n';
}

Venue venueFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  final data = doc.data()!;
  return Venue(
    id: doc.id,
    name: data['name'] as String? ?? doc.id,
    address: data['address'] as String? ?? '',
    published: data['published'] == true,
  );
}

Court courtFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  final data = doc.data()!;
  return Court(
    id: doc.id,
    name: data['name'] as String? ?? doc.id,
    surface: CourtSurface.fromName(data['surface'] as String?),
    active: data['active'] as bool? ?? true,
    order: (data['order'] as num?)?.toInt() ?? 0,
  );
}

Map<String, dynamic> courtToMap(Court court) => {
  'name': court.name,
  'surface': court.surface.name,
  'active': court.active,
  'order': court.order,
};

SlotRef slotFromData(Map<String, dynamic> data) => SlotRef(
  courtId: data['courtId'] as String,
  date: parseDateKey(data['date'] as String),
  hour: (data['hour'] as num).toInt(),
);

Map<String, dynamic> slotToMap(SlotRef slot) => {
  'courtId': slot.courtId,
  'date': dateKey(slot.date),
  'hour': slot.hour,
};

CourtBlock blockFromData(Map<String, dynamic> data) =>
    CourtBlock(slot: slotFromData(data));

Booking bookingFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  final data = doc.data()!;
  final created = data['createdAt'];
  return Booking(
    code: doc.id,
    slot: slotFromData(data),
    venueId: data['venueId'] as String? ?? '',
    venueName: data['venueName'] as String? ?? '',
    courtName: data['courtName'] as String? ?? '',
    surface: CourtSurface.fromName(data['surface'] as String?),
    clientName: data['clientName'] as String? ?? '',
    clientPhone: data['clientPhone'] as String? ?? '',
    createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
    status: data['status'] == 'cancelled'
        ? BookingStatus.cancelled
        : BookingStatus.active,
  );
}
