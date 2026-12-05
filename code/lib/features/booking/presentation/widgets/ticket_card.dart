import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/rali_colors.dart';
import '../../../../app/theme/rali_motion.dart';
import '../../../../core/app_links.dart';
import '../../../../core/date_utils.dart';
import '../../../../core/ui/cut_border.dart';
import '../../../../core/ui/surface_style.dart';
import '../../domain/booking.dart';

/// Dados de uma reserva, com o código e o QR Code.
class PrintedTicket extends StatelessWidget {
  const PrintedTicket({super.key, required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Row('Quadra', '${booking.courtTitle} · ${booking.surface.label}'),
        _Row(
          'Quando',
          '${formatDayShort(booking.slot.date)} · ${hourRange(booking.slot.hour)}',
        ),
        _Row('Em nome de', booking.clientName),
        _Row('Onde', booking.venueName),
        const SizedBox(height: 12),
        Semantics(
          container: true,
          label: 'Código da reserva ${booking.code}',
          child: CutCorner(
            cut: 18,
            color: RaliColors.giz,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Código das ${hourLabel(booking.slot.hour)} · '
                            'guarde para consultar ou cancelar',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: RaliColors.textoSuave,
                            ),
                          ),
                          const SizedBox(height: 6),
                          // O código tem 22 caracteres: encolhe para caber.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              booking.code,
                              maxLines: 1,
                              style: RaliType.display(
                                20,
                                wdth: 80,
                                weight: 800,
                                height: 1.2,
                                tracking: 0.2,
                                color: RaliColors.ferro,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TicketQr(booking: booking, size: 76),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: RaliColors.cal2, width: 2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: RaliColors.textoSuave,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// QR Code que abre o ingresso da reserva (`/e/<espaço>/reserva/<código>`).
class TicketQr extends StatelessWidget {
  const TicketQr({super.key, required this.booking, this.size = 92});

  final Booking booking;
  final double size;

  /// O que o QR Code guarda: o endereço do ingresso.
  String get link => AppLinks.ticket(booking.venueId, booking.code);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      image: true,
      label: 'QR Code do ingresso ${booking.code}',
      child: ExcludeSemantics(
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(5),
          child: QrImageView(
            data: link,
            size: size,
            padding: EdgeInsets.zero,
            backgroundColor: Colors.white,
            eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: RaliColors.ferro,
            ),
            dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: RaliColors.ferro,
            ),
          ),
        ),
      ),
    );
  }
}

/// A reserva em "Minhas reservas", com a situação (ativa ou cancelada).
class ReservationCard extends StatelessWidget {
  const ReservationCard({super.key, required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final animate = !MediaQuery.disableAnimationsOf(context);
    final cancelled = !booking.isActive;
    final ground = booking.surface.color;

    return AnimatedOpacity(
      duration: animate ? RaliMotion.sheet : Duration.zero,
      opacity: cancelled ? 0.8 : 1,
      child: CutCorner(
        cut: 22,
        color: RaliColors.giz,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 96,
                color: cancelled ? const Color(0xFFB5ABA8) : ground,
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      booking.slot.hour.toString().padLeft(2, '0'),
                      style: RaliType.display(
                        46,
                        wdth: 100,
                        height: 0.9,
                        tracking: -1.4,
                        color: cancelled
                            ? RaliColors.ferro.withValues(alpha: 0.55)
                            : RaliColors.ferro,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatDayShort(booking.slot.date),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: RaliColors.ferro,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        color: cancelled ? RaliColors.cal2 : RaliColors.ferro,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: Text(
                          cancelled ? 'Cancelada' : 'Reserva ativa',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: cancelled
                                ? RaliColors.textoSuave
                                : RaliColors.cal,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        booking.courtTitle,
                        style: theme.textTheme.titleLarge?.copyWith(
                          decoration: cancelled
                              ? TextDecoration.lineThrough
                              : null,
                          decorationThickness: 3,
                        ),
                      ),
                      Text(
                        '${booking.surface.label} · em nome de '
                        '${booking.clientName}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: RaliColors.textoSuave,
                        ),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          booking.code,
                          maxLines: 1,
                          style: RaliType.display(
                            15,
                            wdth: 80,
                            weight: 800,
                            height: 1.2,
                            tracking: 0.2,
                            color: RaliColors.ferro,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
