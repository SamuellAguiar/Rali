import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/rali_colors.dart';
import '../../../../app/theme/rali_motion.dart';
import '../../../../core/constants/booking_rules.dart';
import '../../../../core/date_utils.dart';
import '../../../../core/ui/cut_border.dart';
import '../../../../core/ui/phone_formatter.dart';
import '../../../../core/ui/responsive.dart';
import '../../../booking/application/booking_providers.dart';
import '../../../booking/domain/booking.dart';
import '../../../booking/domain/booking_failures.dart';
import '../../../booking/domain/booking_share.dart';
import '../../../booking/domain/court.dart';
import '../../../booking/domain/slot_ref.dart';
import '../../../booking/presentation/widgets/whatsapp_button.dart';
import '../../application/admin_providers.dart';

/// Folha que sobe de baixo no celular; janela no centro no computador.
Future<void> _showSheet(BuildContext context, WidgetBuilder builder) {
  if (context.isDesktop) {
    return showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: RaliColors.ferro2,
        shape: const CutCornerBorder(cut: 18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: builder(context),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: AnimationStyle(
      duration: RaliMotion.sheet,
      reverseDuration: RaliMotion.sheet,
      curve: RaliMotion.sheetCurve,
    ),
    backgroundColor: RaliColors.ferro2,
    builder: builder,
  );
}

/// Folha para bloquear um horário livre (de 1 a 3 horas seguidas).
Future<void> showBlockSheet(BuildContext context, Court court, SlotRef slot) =>
    _showSheet(context, (_) => _BlockSheet(court: court, slot: slot));

/// Folha de uma reserva: quem reservou, como falar com a pessoa e o
/// cancelamento com o motivo enviado pelo WhatsApp.
Future<void> showBookingSheet(BuildContext context, Booking booking) =>
    _showSheet(context, (_) => _BookingSheet(booking: booking));

/// Folha de um bloqueio, com a opção de desbloquear.
Future<void> showUnblockSheet(
  BuildContext context,
  Court court,
  SlotRef slot,
  String reason,
) => _showSheet(
  context,
  (_) => _UnblockSheet(court: court, slot: slot, reason: reason),
);

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.kicker,
    required this.title,
    required this.children,
  });

  final String kicker;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!context.isDesktop) ...[
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  color: RaliColors.giz.withValues(alpha: 0.3),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        kicker,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: RaliColors.textoNoite,
                        ),
                      ),
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: theme.textTheme.headlineMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: RaliColors.ferro3,
                    fixedSize: const Size(44, 44),
                    shape: const RoundedRectangleBorder(),
                  ),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _BlockSheet extends ConsumerStatefulWidget {
  const _BlockSheet({required this.court, required this.slot});

  final Court court;
  final SlotRef slot;

  @override
  ConsumerState<_BlockSheet> createState() => _BlockSheetState();
}

class _BlockSheetState extends ConsumerState<_BlockSheet> {
  final _reason = TextEditingController();
  int _hours = 1;
  bool _saving = false;
  String? _error;

  int get _maxHours {
    final left = BookingRules.closingHour - widget.slot.hour;
    return left < 3 ? left : 3;
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _block() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(adminRepositoryProvider);
    final navigator = Navigator.of(context);
    try {
      for (var i = 0; i < _hours; i++) {
        await repo.blockSlot(
          SlotRef(
            courtId: widget.slot.courtId,
            date: widget.slot.date,
            hour: widget.slot.hour + i,
          ),
          reason: _reason.text,
        );
      }
      navigator.pop();
    } on BookingFailure catch (failure) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = failure.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _SheetFrame(
      kicker: '${widget.court.title} · ${formatDayShort(widget.slot.date)}',
      title: 'Bloquear ${hourLabel(widget.slot.hour)}',
      children: [
        Row(
          children: [
            for (var h = 1; h <= _maxHours; h++) ...[
              if (h > 1) const SizedBox(width: 4),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: _hours == h,
                  label: '$h ${h == 1 ? 'hora' : 'horas'}',
                  child: Material(
                    color: _hours == h ? RaliColors.giz : RaliColors.ferro3,
                    child: InkWell(
                      onTap: () => setState(() => _hours = h),
                      child: SizedBox(
                        height: 44,
                        child: Center(
                          child: ExcludeSemantics(
                            child: Text(
                              '${h}h',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: _hours == h
                                    ? RaliColors.ferro
                                    : RaliColors.giz,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _reason,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Motivo (opcional)',
            hintText: 'Manutenção da rede',
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: const Color(0xFFFF8A80),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _saving ? null : _block,
          child: Text('Bloquear ${_hours == 1 ? '1 hora' : '$_hours horas'}'),
        ),
      ],
    );
  }
}

enum _BookingStage { details, cancelling, cancelled }

class _BookingSheet extends ConsumerStatefulWidget {
  const _BookingSheet({required this.booking});

  final Booking booking;

  @override
  ConsumerState<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends ConsumerState<_BookingSheet> {
  static const _maxReasonLength = 200;

  final _reason = TextEditingController();
  late Booking _booking = widget.booking;
  _BookingStage _stage = _BookingStage.details;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  /// Cancela como o cliente faria com o código: libera o horário e o limite
  /// do dia. A mensagem com o motivo sai depois, pelo WhatsApp.
  Future<void> _cancel() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    String? error;
    try {
      final cancelled = await ref
          .read(bookingRepositoryProvider)
          .cancelBooking(_booking.code);
      if (!mounted) return;
      setState(() {
        _booking = cancelled;
        _stage = _BookingStage.cancelled;
        _saving = false;
      });
      return;
    } on BookingFailure catch (failure) {
      error = failure.message;
    } on Exception {
      error = 'Não foi possível cancelar agora. Verifique sua conexão.';
    }
    if (mounted) {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = _booking;
    return _SheetFrame(
      kicker: '${booking.courtTitle} · ${formatDayShort(booking.slot.date)}',
      title: hourRange(booking.slot.hour),
      children: switch (_stage) {
        _BookingStage.details => _details(context),
        _BookingStage.cancelling => _cancelForm(context),
        _BookingStage.cancelled => _cancelledNotice(context),
      },
    );
  }

  List<Widget> _details(BuildContext context) {
    final theme = Theme.of(context);
    final booking = _booking;
    final phone = PhoneTextFormatter.format(booking.clientPhone);
    return [
      Container(
        color: RaliColors.ferro3,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              booking.clientName,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: RaliColors.giz,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              phone,
              style: theme.textTheme.titleMedium?.copyWith(
                color: RaliColors.giz,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              booking.code,
              style: theme.textTheme.titleMedium?.copyWith(
                color: RaliPisos.ouro,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              booking.isActive ? 'Reserva ativa' : 'Reserva cancelada',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: booking.isActive
                    ? RaliColors.giz
                    : const Color(0xFFFF8A80),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          await Clipboard.setData(ClipboardData(text: booking.clientPhone));
          messenger.showSnackBar(
            const SnackBar(content: Text('Telefone copiado.')),
          );
        },
        child: const Text('Copiar telefone'),
      ),
      if (booking.isActive) ...[
        const SizedBox(height: 8),
        WhatsAppButton(
          bookings: [booking],
          label: 'Enviar confirmação por WhatsApp',
          outlined: true,
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => setState(() => _stage = _BookingStage.cancelling),
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.colorScheme.error,
          ),
          child: const Text('Cancelar reserva'),
        ),
      ],
    ];
  }

  List<Widget> _cancelForm(BuildContext context) {
    final theme = Theme.of(context);
    final ready = _reason.text.trim().isNotEmpty && !_saving;
    return [
      Text(
        'Cancelar a reserva de ${_booking.clientName}?',
        style: theme.textTheme.titleLarge?.copyWith(color: RaliColors.giz),
      ),
      const SizedBox(height: 6),
      Text(
        'O horário volta a ficar livre. Depois você envia o motivo para o '
        'cliente pelo WhatsApp.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: RaliColors.textoNoite,
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _reason,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        maxLength: _maxReasonLength,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'Motivo do cancelamento',
          hintText: 'Chuva forte: a quadra está alagada.',
        ),
      ),
      if (_error != null) ...[
        const SizedBox(height: 4),
        Text(
          _error!,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.error,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
      const SizedBox(height: 12),
      FilledButton(
        onPressed: ready ? _cancel : null,
        style: FilledButton.styleFrom(
          backgroundColor: RaliColors.perigo,
          foregroundColor: RaliColors.giz,
        ),
        child: const Text('Confirmar cancelamento'),
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _saving
            ? null
            : () => setState(() {
                _stage = _BookingStage.details;
                _error = null;
              }),
        child: const Text('Voltar'),
      ),
    ];
  }

  List<Widget> _cancelledNotice(BuildContext context) {
    final theme = Theme.of(context);
    return [
      Semantics(
        liveRegion: true,
        child: Text(
          'Reserva cancelada.',
          style: theme.textTheme.headlineSmall?.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        'O horário está livre de novo. Agora avise o cliente: a mensagem com '
        'o motivo já abre pronta no WhatsApp.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: RaliColors.textoNoite,
        ),
      ),
      const SizedBox(height: 16),
      WhatsAppButton(
        bookings: [_booking],
        label: 'Enviar o motivo pelo WhatsApp',
        message: BookingShare.cancellationText(_booking, reason: _reason.text),
      ),
    ];
  }
}

class _UnblockSheet extends ConsumerWidget {
  const _UnblockSheet({
    required this.court,
    required this.slot,
    required this.reason,
  });

  final Court court;
  final SlotRef slot;
  final String reason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return _SheetFrame(
      kicker: '${court.title} · ${formatDayShort(slot.date)}',
      title: 'Bloqueio das ${hourLabel(slot.hour)}',
      children: [
        Text(
          reason.isEmpty ? 'Sem motivo informado.' : 'Motivo: $reason',
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () async {
            final navigator = Navigator.of(context);
            await ref.read(adminRepositoryProvider).unblockSlot(slot);
            navigator.pop();
          },
          child: const Text('Desbloquear horário'),
        ),
      ],
    );
  }
}
