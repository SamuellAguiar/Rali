import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/rali_colors.dart';
import '../../../../core/constants/booking_rules.dart';
import '../../../../core/date_utils.dart';
import '../../../../core/ui/phone_formatter.dart';
import '../../application/booking_draft.dart';
import '../../application/booking_providers.dart';
import '../../application/confirm_booking.dart';
import '../../domain/booking_failures.dart';
import '../../domain/booking_policy.dart';
import '../../domain/court.dart';

/// Abre o formulário de dados numa folha (layout de celular).
Future<void> showBookingFormSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: RaliColors.cal,
    shape: const RoundedRectangleBorder(),
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: const SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: BookingForm(inSheet: true),
      ),
    ),
  );
}

/// Horários escolhidos, nome, telefone e o botão de confirmar.
///
/// No computador fica fixo ao lado da grade; no celular abre numa folha.
class BookingForm extends ConsumerStatefulWidget {
  const BookingForm({super.key, this.inSheet = false});

  final bool inSheet;

  @override
  ConsumerState<BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends ConsumerState<BookingForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final slots = ref.read(bookingDraftProvider).sorted;
    if (slots.isEmpty) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    final result = await confirmSlots(
      ref.read(bookingRepositoryProvider),
      slots: slots,
      clientName: _name.text,
      clientPhone: _phone.text,
    );
    if (!mounted) return;

    if (result.created.isNotEmpty) {
      final router = GoRouter.of(context);
      final messenger = ScaffoldMessenger.of(context);
      final codes = result.created.map((b) => b.code).join(',');
      ref.read(bookingDraftProvider.notifier).clear();
      if (widget.inSheet) Navigator.of(context).pop();
      router.go(AppRoutes.ticketFor(result.created.first.venueId, codes));
      if (result.failure != null) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Reservamos só parte dos horários. ${result.failure!.message}',
            ),
          ),
        );
      }
      return;
    }

    final failure = result.failure;
    setState(() {
      _submitting = false;
      // O horário foi ocupado enquanto o cliente preenchia os dados.
      if (failure is SlotUnavailable) {
        ref.read(bookingDraftProvider.notifier).toggle(slots.first);
      }
      _error = failure?.message ?? 'Não foi possível reservar. Tente de novo.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final draft = ref.watch(bookingDraftProvider);
    final notifier = ref.read(bookingDraftProvider.notifier);
    final courts = ref.watch(courtsProvider).value ?? const <Court>[];
    final slots = draft.sorted;

    String courtName(String id) =>
        courts.where((c) => c.id == id).firstOrNull?.title ?? 'Quadra';

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Sua reserva',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
              ),
              if (widget.inSheet)
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (slots.isEmpty)
            Text(
              'Toque nos horários livres para escolher. Até '
              '${BookingRules.maxBookingsPerClientPerDay} por dia.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: RaliColors.textoSuave,
              ),
            )
          else
            for (final slot in slots)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                color: RaliColors.cal2,
                padding: const EdgeInsets.only(left: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            courtName(slot.courtId),
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            '${formatDayShort(slot.date)} · '
                            '${hourRange(slot.hour)}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: RaliColors.textoSuave,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip:
                          'Remover ${courtName(slot.courtId)} '
                          '${hourLabel(slot.hour)}',
                      onPressed: _submitting
                          ? null
                          : () => notifier.toggle(slot),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
          if (draft.limitHit)
            _Alert(
              'Você já escolheu ${BookingRules.maxBookingsPerClientPerDay} '
              'horários nesse dia. Remova um para escolher outro.',
            ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(
              labelText: 'Nome completo',
              hintText: 'Maria Souza',
            ),
            validator: (value) =>
                BookingPolicy.normalizeName(value ?? '') == null
                ? 'Informe seu nome completo.'
                : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.telephoneNumber],
            inputFormatters: const [PhoneTextFormatter()],
            decoration: const InputDecoration(
              labelText: 'Telefone',
              hintText: '(31) 90000-0000',
            ),
            validator: (value) =>
                BookingPolicy.normalizePhone(value ?? '') == null
                ? 'Informe um telefone com DDD.'
                : null,
            onFieldSubmitted: (_) =>
                _submitting || slots.isEmpty ? null : _submit(),
          ),
          const SizedBox(height: 10),
          Text(
            'Só o proprietário vê esses dados, para falar com você sobre a '
            'reserva.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: RaliColors.textoSuave,
            ),
          ),
          if (_error != null) _Alert(_error!),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submitting || slots.isEmpty ? null : _submit,
            child: _submitting
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    slots.length > 1
                        ? 'Confirmar ${slots.length} reservas'
                        : 'Confirmar reserva',
                  ),
          ),
        ],
      ),
    );
  }
}

class _Alert extends StatelessWidget {
  const _Alert(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: RaliColors.perigo, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
