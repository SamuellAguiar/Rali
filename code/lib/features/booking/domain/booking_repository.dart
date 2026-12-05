import 'booking.dart';
import 'court.dart';
import 'court_block.dart';
import 'slot_ref.dart';

/// Operações da área do cliente.
abstract interface class BookingRepository {
  /// Quadras em ordem de exibição. [onlyActive] esconde as desativadas.
  Stream<List<Court>> watchCourts({bool onlyActive = true});

  /// Horários reservados entre [from] e [to] (inclusive). Sem dados pessoais.
  Stream<List<SlotRef>> watchBookedSlots(DateTime from, DateTime to);

  /// Horários bloqueados entre [from] e [to] (inclusive).
  Stream<List<CourtBlock>> watchBlocks(DateTime from, DateTime to);

  /// Cria a reserva de um horário.
  ///
  /// Lança [SlotUnavailable], [DailyLimitReached] ou [InvalidBookingData]
  /// (ver `booking_failures.dart`).
  Future<Booking> createBooking({
    required SlotRef slot,
    required String clientName,
    required String clientPhone,
  });

  /// Busca pelo código; `null` se não existir ou o código for inválido.
  Future<Booking?> findByCode(String code);

  /// Cancela e libera o horário. Lança [BookingNotFound] ou [AlreadyCancelled].
  Future<Booking> cancelBooking(String code);
}

/// Operações da área do proprietário (exige login).
abstract interface class AdminRepository {
  /// Publica ou despublica o espaço. Só espaços publicados aparecem para os
  /// clientes; publicar exige e-mail confirmado (as regras conferem).
  Future<void> setVenuePublished({required bool published});

  /// Altera o nome e o endereço do espaço do proprietário. O id (e o link)
  /// do espaço não mudam; reservas antigas mantêm o nome da época.
  Future<void> updateVenue({required String name, String address = ''});

  /// Reservas do espaço (ativas e canceladas), da mais antiga para a mais nova.
  ///
  /// Com [from] e [to], só as do período (inclusive).
  Stream<List<Booking>> watchBookings({DateTime? from, DateTime? to});

  /// Bloqueia o horário. O [reason] fica num documento que só o proprietário lê.
  Future<void> blockSlot(SlotRef slot, {String reason = ''});

  /// Motivos dos bloqueios, por id do horário (`ouro_20261103_16`).
  Stream<Map<String, String>> watchBlockNotes();

  Future<void> unblockSlot(SlotRef slot);

  Future<void> addCourt({required String name, required CourtSurface surface});

  /// Altera nome e piso. O código (id) da quadra não muda, então os horários
  /// já reservados continuam valendo; reservas antigas mantêm o nome da época.
  Future<void> updateCourt(
    String courtId, {
    required String name,
    required CourtSurface surface,
  });

  Future<void> setCourtActive(String courtId, {required bool active});

  /// Cria as três quadras de exemplo se ainda não houver nenhuma.
  Future<void> ensureDefaultCourts();
}
