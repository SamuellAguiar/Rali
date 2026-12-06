import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/rali_colors.dart';
import '../../../../app/theme/rali_motion.dart';
import '../../../../core/ui/call_stamp.dart';
import '../../../../core/ui/responsive.dart';
import '../../../../core/ui/sun.dart';
import '../../../../core/ui/surface_style.dart';
import '../../application/booking_providers.dart';
import '../../domain/booking.dart';
import '../widgets/ticket_card.dart';
import '../widgets/whatsapp_button.dart';

/// Ingresso de uma ou mais reservas. A rota recebe os códigos separados por
/// vírgula (`/reserva/TN-AAAA-...,TN-BBBB-...`).
class TicketPage extends ConsumerStatefulWidget {
  const TicketPage({super.key, required this.codes});

  final List<String> codes;

  @override
  ConsumerState<TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends ConsumerState<TicketPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drop = AnimationController(
    vsync: this,
    duration: RaliMotion.ballDrop,
  );

  @override
  void initState() {
    super.initState();
    _drop.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _drop.value = 1;
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final venueId = ref.watch(venueIdProvider) ?? '';

    final bookings = [
      for (final code in widget.codes) ref.watch(bookingByCodeProvider(code)),
    ];
    final loading = bookings.any((b) => b.isLoading && !b.hasValue);
    final found = <Booking>[
      for (final b in bookings)
        if (b.value != null) b.value!,
    ];
    final first = found.firstOrNull;
    final ground = first?.surface.color ?? RaliPisos.ouro;

    return Scaffold(
      backgroundColor: RaliColors.cal,
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: MaxWidth(
                width: 640,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      color: ground,
                      padding: EdgeInsets.only(
                        top: MediaQuery.paddingOf(context).top + 12,
                        bottom: 12,
                      ),
                      // A bola cai numa camada própria: o resto do ingresso
                      // não é redesenhado a cada quadro.
                      child: ExcludeSemantics(
                        child: RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: _drop,
                            builder: (context, _) => Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxHeight: 240,
                                ),
                                child: AspectRatio(
                                  aspectRatio: (23.77 + 6) / (10.97 + 6),
                                  child: CustomPaint(
                                    painter: SunCourtPainter(
                                      ground: ground,
                                      hour: 12.5,
                                      shadowStrength: 0,
                                      ball: first == null ? null : _drop.value,
                                      markColor:
                                          first?.surface.shade ??
                                          RaliPisos.ouroSombra,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                      child: found.isEmpty
                          ? Text(
                              'Não encontramos essa reserva.',
                              style: theme.textTheme.titleLarge,
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // O carimbo do juiz de linha: a bola foi dentro.
                                ExcludeSemantics(
                                  child: CallStamp(
                                    text: 'Dentro.',
                                    color: RaliColors.ferro,
                                    size:
                                        MediaQuery.sizeOf(context).width
                                            .clamp(320.0, 640.0) *
                                        0.18,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Semantics(
                                  header: true,
                                  child: Text(
                                    found.length > 1
                                        ? 'Reservas confirmadas.'
                                        : 'Reserva confirmada.',
                                    style: RaliType.display(
                                      30,
                                      wdth: 100,
                                      height: 1,
                                      color: RaliColors.ferro,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  found.length > 1
                                      ? 'Guarde os códigos: com eles você '
                                            'consulta e cancela.'
                                      : 'Guarde o código: com ele você '
                                            'consulta e cancela.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: RaliColors.textoSuave,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                for (final (i, booking) in found.indexed) ...[
                                  if (i > 0) const SizedBox(height: 22),
                                  PrintedTicket(booking: booking),
                                ],
                              ],
                            ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        20,
                        20,
                        16 + MediaQuery.paddingOf(context).bottom,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (found.isNotEmpty) ...[
                            WhatsAppButton(
                              bookings: found,
                              label: 'Enviar para o meu WhatsApp',
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: () => context.go(
                                AppRoutes.lookupFor(venueId, found.first.code),
                              ),
                              child: const Text('Ver em minhas reservas'),
                            ),
                          ] else
                            FilledButton(
                              onPressed: () =>
                                  context.go(AppRoutes.bookingLookup(venueId)),
                              child: const Text('Ver em minhas reservas'),
                            ),
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: () =>
                                context.go(AppRoutes.venueHome(venueId)),
                            child: const Text('Fazer outra reserva'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
