import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/rali_colors.dart';
import '../../../../core/date_utils.dart';
import '../../../../core/ui/call_stamp.dart';
import '../../../../core/ui/responsive.dart';
import '../../../../core/ui/rodo_slider.dart';
import '../../../../core/ui/surface_style.dart';
import '../../application/booking_providers.dart';
import '../../domain/booking.dart';
import '../../domain/booking_failures.dart';
import '../../domain/booking_policy.dart';
import '../widgets/ticket_card.dart';
import '../widgets/whatsapp_button.dart';

/// "Minhas reservas": consulta e cancelamento pelo código.
class BookingLookupPage extends ConsumerStatefulWidget {
  const BookingLookupPage({super.key, this.initialCode});

  final String? initialCode;

  @override
  ConsumerState<BookingLookupPage> createState() => _BookingLookupPageState();
}

class _BookingLookupPageState extends ConsumerState<BookingLookupPage> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialCode ?? '',
  );
  String? _code;

  @override
  void initState() {
    super.initState();
    if (widget.initialCode != null) _code = widget.initialCode;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search() {
    FocusScope.of(context).unfocus();
    setState(() => _code = _controller.text.trim());
  }

  Future<void> _cancel(Booking booking) async {
    final messenger = ScaffoldMessenger.of(context);
    // A confirmação é passar o rodo pela trilha inteira (ou Enter, ou o
    // leitor de tela).
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _CancelDialog(booking: booking),
    );
    if (confirmed != true) return;
    try {
      await ref.read(bookingRepositoryProvider).cancelBooking(booking.code);
      ref.invalidate(bookingByCodeProvider(booking.code));
    } on BookingFailure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final code = _code;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        MaxWidth(
          width: 640,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Minhas reservas',
                  style: theme.textTheme.headlineLarge,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Digite o código que você recebeu ao reservar.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: RaliColors.textoSuave,
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _controller,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                enableSuggestions: false,
                // O código tem 22 caracteres (TN-XXXX-XXXX-XXXX-XXXX); com
                // espaços ao colar, cabe com folga em 40.
                maxLength: 40,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 17,
                  letterSpacing: 0.4,
                ),
                decoration: const InputDecoration(
                  labelText: 'Código da reserva',
                  hintText: 'TN-4K7Q-9XM2-B3HD-PW6A',
                  counterText: '',
                ),
                onSubmitted: (_) => _search(),
              ),
              const SizedBox(height: 10),
              FilledButton(onPressed: _search, child: const Text('Consultar')),
              const SizedBox(height: 18),
              if (code != null) _Result(code: code, onCancel: _cancel),
            ],
          ),
        ),
      ],
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({required this.code, required this.onCancel});

  final String code;
  final Future<void> Function(Booking) onCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final normalized = BookingPolicy.normalizeCode(code);
    if (normalized == null) {
      return const _Notice(
        'Esse código não parece certo. Ele é assim: TN-4K7Q-9XM2-B3HD-PW6A.',
      );
    }
    final booking = ref.watch(bookingByCodeProvider(normalized));

    return booking.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => const _Notice(
        'Não foi possível consultar agora. Verifique sua conexão.',
      ),
      data: (value) {
        if (value == null) {
          return const _Notice('Não encontramos uma reserva com esse código.');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!value.isActive) ...[
              // O carimbo do juiz de linha: fora.
              ExcludeSemantics(
                child: CallStamp(
                  text: 'Fora.',
                  color: RaliColors.perigo,
                  size: 64,
                  delay: Duration.zero,
                ),
              ),
              const SizedBox(height: 12),
            ],
            ReservationCard(booking: value),
            const SizedBox(height: 16),
            if (value.isActive) ...[
              WhatsAppButton(
                bookings: [value],
                label: 'Enviar ingresso por WhatsApp',
                outlined: true,
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => onCancel(value),
                style: OutlinedButton.styleFrom(
                  foregroundColor: RaliColors.perigo,
                ),
                child: const Text('Cancelar reserva'),
              ),
            ] else
              FilledButton(
                onPressed: () => context.go(AppRoutes.venueHome(value.venueId)),
                child: const Text('Fazer nova reserva'),
              ),
          ],
        );
      },
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: RaliColors.cal2,
      padding: const EdgeInsets.all(16),
      child: Semantics(
        liveRegion: true,
        child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
      ),
    );
  }
}

/// Confirmação do cancelamento: passar o rodo cancela, "Voltar" desiste.
class _CancelDialog extends StatelessWidget {
  const _CancelDialog({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Cancelar a reserva?',
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${booking.courtTitle}, ${hourRange(booking.slot.hour)}. '
                'O horário volta a ficar livre para outras pessoas.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 18),
              RodoSlider(
                label: 'Passe o rodo para cancelar',
                trackColor: booking.surface.shade,
                onCompleted: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Voltar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
