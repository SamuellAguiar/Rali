import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/booking_rules.dart';
import '../../../core/date_utils.dart';
import '../domain/slot_ref.dart';
import 'booking_providers.dart';

/// O que o cliente está montando antes de confirmar.
class BookingDraft extends Equatable {
  const BookingDraft({
    required this.date,
    this.slots = const [],
    this.limitHit = false,
  });

  /// Dia mostrado na grade de horários.
  final DateTime date;

  /// Horários escolhidos (podem ser de quadras e dias diferentes).
  final List<SlotRef> slots;

  /// O cliente tentou passar do limite de reservas por dia.
  final bool limitHit;

  bool isSelected(SlotRef slot) => slots.contains(slot);

  int countOn(DateTime day) =>
      slots.where((s) => s.date == dateOnly(day)).length;

  /// Escolhidos em ordem de data e hora.
  List<SlotRef> get sorted => [...slots]
    ..sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      return byDate != 0 ? byDate : a.hour.compareTo(b.hour);
    });

  BookingDraft copyWith({
    DateTime? date,
    List<SlotRef>? slots,
    bool? limitHit,
  }) => BookingDraft(
    date: date ?? this.date,
    slots: slots ?? this.slots,
    limitHit: limitHit ?? this.limitHit,
  );

  @override
  List<Object?> get props => [date, slots, limitHit];
}

class BookingDraftNotifier extends Notifier<BookingDraft> {
  @override
  BookingDraft build() {
    // Trocar de espaço descarta o que estava sendo montado.
    ref.watch(venueIdProvider);
    return BookingDraft(date: ref.read(todayProvider));
  }

  void selectDate(DateTime date) =>
      state = state.copyWith(date: dateOnly(date), limitHit: false);

  /// Escolhe ou desfaz um horário. Passar de
  /// [BookingRules.maxBookingsPerClientPerDay] por dia ativa [BookingDraft.limitHit].
  void toggle(SlotRef slot) {
    if (state.isSelected(slot)) {
      state = state.copyWith(
        slots: [
          for (final s in state.slots)
            if (s != slot) s,
        ],
        limitHit: false,
      );
      return;
    }
    if (state.countOn(slot.date) >= BookingRules.maxBookingsPerClientPerDay) {
      state = state.copyWith(limitHit: true);
      return;
    }
    state = state.copyWith(slots: [...state.slots, slot], limitHit: false);
  }

  void clear() => state = BookingDraft(date: ref.read(todayProvider));
}

final bookingDraftProvider =
    NotifierProvider<BookingDraftNotifier, BookingDraft>(
      BookingDraftNotifier.new,
    );
