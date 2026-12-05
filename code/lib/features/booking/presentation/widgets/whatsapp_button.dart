import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/url_opener.dart';
import '../../domain/booking.dart';
import '../../domain/booking_share.dart';

/// Abre o WhatsApp na conversa com o telefone da reserva, com a confirmação
/// das [bookings] e o link do ingresso já escritos. Quem envia é o usuário.
class WhatsAppButton extends ConsumerWidget {
  const WhatsAppButton({
    super.key,
    required this.bookings,
    required this.label,
    this.outlined = false,
    this.message,
  });

  final List<Booking> bookings;
  final String label;
  final bool outlined;

  /// Texto da mensagem; sem ele, vai a confirmação das [bookings].
  final String? message;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = BookingShare.whatsappUri(
      phone: bookings.first.clientPhone,
      text: message ?? BookingShare.confirmationText(bookings),
    );
    var opened = false;
    try {
      opened = await ref.read(urlOpenerProvider)(uri);
    } on Exception {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o WhatsApp.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (bookings.isEmpty) return const SizedBox.shrink();
    const icon = Icon(Icons.chat_outlined, size: 20);
    final text = FittedBox(fit: BoxFit.scaleDown, child: Text(label));
    return outlined
        ? OutlinedButton.icon(
            onPressed: () => _open(context, ref),
            icon: icon,
            label: text,
          )
        : FilledButton.icon(
            onPressed: () => _open(context, ref),
            icon: icon,
            label: text,
          );
  }
}
