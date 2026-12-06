import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/rali_colors.dart';
import '../../../../app/theme/rali_motion.dart';
import '../../../../core/clock.dart';
import '../../../../core/constants/booking_rules.dart';
import '../../../../core/date_utils.dart';
import '../../../../core/ui/cut_border.dart';
import '../../../../core/ui/rali_wordmark.dart';
import '../../../../core/ui/responsive.dart';
import '../../../../core/ui/sun.dart';
import '../../../../core/ui/surface_style.dart';
import '../../../venue/application/venue_providers.dart';
import '../../../venue/domain/venue.dart';
import '../../application/booking_draft.dart';
import '../../application/booking_providers.dart';
import '../../domain/availability.dart';
import '../../domain/court.dart';
import '../../domain/slot_ref.dart';
import '../widgets/booking_form.dart';

/// Tela de reserva: o dia, as quadras com os horários do dia e o formulário.
///
/// No computador o formulário fica numa coluna à direita; no celular aparece
/// uma barra com os horários escolhidos e o botão de continuar.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final venue = ref.watch(currentVenueProvider);
    final desktop = context.isDesktop;

    // Link errado ou espaço não publicado.
    if (venue.hasError || (venue.hasValue && venue.value?.published != true)) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
        children: [
          const _Message(
            title: 'Não encontramos esse espaço.',
            detail: 'Confira o link ou escolha outro espaço.',
          ),
          Center(
            child: TextButton(
              onPressed: () => context.go(AppRoutes.venues),
              child: const Text('Ver os espaços'),
            ),
          ),
        ],
      );
    }

    final agenda = _Agenda(venue: venue.value, desktop: desktop);
    if (desktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: agenda),
          Container(
            width: 380,
            color: RaliColors.giz,
            child: const SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, 28, 24, 32),
              child: BookingForm(),
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        Expanded(child: agenda),
        const _SelectionBar(),
      ],
    );
  }
}

class _Agenda extends ConsumerWidget {
  const _Agenda({required this.venue, required this.desktop});

  final Venue? venue;
  final bool desktop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final venueCount = ref.watch(venuesProvider).value?.length ?? 0;
    final courts = ref.watch(courtsProvider);
    final draft = ref.watch(bookingDraftProvider);
    final days = ref.watch(bookableDaysProvider);
    final today = ref.watch(todayProvider);
    final pad = desktop ? 32.0 : 20.0;

    return ListView(
      padding: EdgeInsets.fromLTRB(pad, desktop ? 28 : 14, pad, 32),
      children: [
        if (!desktop)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // A sombra da marca acompanha o sol, numa camada própria.
                RepaintBoundary(
                  child: SunSweep(
                    builder: (context, hour) =>
                        RaliWordmark(size: 30, hour: hour),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(child: _VenueName(venue: venue, alignEnd: true)),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: _VenueName(venue: venue, alignEnd: false),
          ),
        Semantics(
          header: true,
          child: Text(
            'Escolha o dia e o horário.',
            style: RaliType.display(
              desktop ? 36 : 28,
              wdth: 100,
              height: 1,
              color: RaliColors.ferro,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Toque nos horários livres. Cada horário tem 1 hora e você pode '
          'reservar até ${BookingRules.maxBookingsPerClientPerDay} por dia.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: RaliColors.textoSuave,
          ),
        ),
        const SizedBox(height: 16),
        _DaySelector(
          days: days,
          today: today,
          selected: draft.date,
          onSelected: ref.read(bookingDraftProvider.notifier).selectDate,
        ),
        const SizedBox(height: 18),
        courts.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => _Message(
            title: 'Não foi possível carregar as quadras.',
            detail: 'Verifique sua conexão e tente de novo.',
            action: TextButton(
              onPressed: () => ref.invalidate(courtsProvider),
              child: const Text('Tentar de novo'),
            ),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const _Message(
                title: 'Nenhuma quadra disponível agora.',
                detail: 'Volte mais tarde ou fale com o proprietário.',
              );
            }
            return LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 760 ? 2 : 1;
                final width =
                    (constraints.maxWidth - (columns - 1) * 16) / columns;
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final (i, court) in list.indexed)
                      SizedBox(
                        width: width,
                        child: _CourtSlots(court: court, index: i),
                      ),
                  ],
                );
              },
            );
          },
        ),
        if (!desktop) ...[
          const SizedBox(height: 20),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              children: [
                if (venueCount > 1)
                  TextButton(
                    onPressed: () => context.go(AppRoutes.venues),
                    child: const Text('Trocar de espaço'),
                  ),
                TextButton(
                  onPressed: () => context.go(AppRoutes.adminLogin),
                  child: const Text('Sou o proprietário'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _VenueName extends StatelessWidget {
  const _VenueName({required this.venue, required this.alignEnd});

  final Venue? venue;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final v = venue;
    if (v == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          v.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (v.address.isNotEmpty)
          Text(
            v.address,
            textAlign: alignEnd ? TextAlign.end : TextAlign.start,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: RaliColors.textoSuave,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}

/// Os dias que podem ser reservados (hoje e os próximos 6).
class _DaySelector extends StatelessWidget {
  const _DaySelector({
    required this.days,
    required this.today,
    required this.selected,
    required this.onSelected,
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final day = days[i];
          final isSelected = day == selected;
          final fg = isSelected ? RaliColors.cal : RaliColors.ferro;
          return Semantics(
            button: true,
            selected: isSelected,
            label: '${relativeWeekday(day, today)}, ${formatDayLong(day)}',
            child: Material(
              color: isSelected ? RaliColors.ferro : RaliColors.cal2,
              child: InkWell(
                key: ValueKey('dia-${dateKey(day)}'),
                onTap: () => onSelected(day),
                child: SizedBox(
                  width: 62,
                  child: ExcludeSemantics(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          relativeWeekday(day, today),
                          style: RaliType.body(
                            13,
                            weight: 700,
                            height: 1.1,
                            color: fg,
                          ),
                        ),
                        Text(
                          '${day.day}',
                          style: RaliType.display(
                            22,
                            wdth: 100,
                            height: 1.05,
                            tracking: 0,
                            color: fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Uma quadra: o cartaz na cor do piso e os horários do dia escolhido.
class _CourtSlots extends ConsumerStatefulWidget {
  const _CourtSlots({required this.court, required this.index});

  final Court court;

  /// Posição da quadra na lista: defasa o sol de cada cartaz.
  final int index;

  @override
  ConsumerState<_CourtSlots> createState() => _CourtSlotsState();
}

class _CourtSlotsState extends ConsumerState<_CourtSlots> {
  /// Hora sob o mouse (computador): a sombra mostra como ela fica. Só o
  /// cartaz escuta essa mudança; os horários não são refeitos.
  final _hover = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _hover.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final court = widget.court;
    final draft = ref.watch(bookingDraftProvider);
    final availability = ref.watch(availabilityProvider);
    final now = ref.watch(clockProvider)();
    final data = availability.value;
    final date = draft.date;
    final hours = [
      for (final h in BookingRules.hours)
        if (data == null ||
            data.statusOf(
                  SlotRef(courtId: court.id, date: date, hour: h),
                  now,
                ) !=
                SlotStatus.past)
          h,
    ];
    final free = data?.freeHours(court.id, date, now).length;
    final picked = [
      for (final s in draft.slots)
        if (s.courtId == court.id && s.date == date) s.hour,
    ];

    return CutCorner(
      cut: 22,
      color: RaliColors.giz,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ValueListenableBuilder<int?>(
            valueListenable: _hover,
            builder: (context, hover, _) => _CourtPoster(
              court: court,
              phase: widget.index * 0.6,
              hour: hover ?? picked.lastOrNull,
              freeLabel: free == null
                  ? null
                  : free == 1
                  ? '1 horário livre'
                  : '$free horários livres',
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            child: data == null
                ? availability.hasError
                      ? Text(
                          'Não foi possível carregar os horários.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: RaliColors.perigo,
                          ),
                        )
                      : const Center(child: CircularProgressIndicator())
                : hours.isEmpty
                ? Text(
                    'Não há mais horários neste dia.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: RaliColors.textoSuave,
                    ),
                  )
                : Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final h in hours)
                        _HourChip(
                          court: court,
                          slot: SlotRef(courtId: court.id, date: date, hour: h),
                          status: data.statusOf(
                            SlotRef(courtId: court.id, date: date, hour: h),
                            now,
                          ),
                          onHover: (inside) {
                            if (inside) {
                              _hover.value = h;
                            } else if (_hover.value == h) {
                              _hover.value = null;
                            }
                          },
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// O cartaz da quadra: o piso visto de cima com a sombra da rede. Ao abrir, o
/// sol percorre o dia até a hora de agora e para; ao escolher (ou passar o
/// mouse sobre) uma hora, a sombra vai até ela e aparece o numeral, que estica
/// quando a sombra fica comprida.
class _CourtPoster extends StatelessWidget {
  const _CourtPoster({
    required this.court,
    required this.phase,
    required this.hour,
    required this.freeLabel,
  });

  final Court court;
  final double phase;

  /// Hora escolhida ou sob o mouse; `null` deixa o sol na hora de agora.
  final int? hour;
  final String? freeLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ground = court.surface.color;
    final still = MediaQuery.disableAnimationsOf(context);
    final target = hour;

    return Stack(
      children: [
        // Só o desenho da quadra anima, numa camada própria: os textos do
        // cartão e os horários não são refeitos nem redesenhados a cada
        // quadro.
        Positioned.fill(
          child: RepaintBoundary(
            child: ExcludeSemantics(
              child: SunSweep(
                phase: phase,
                // Com uma hora escolhida, o sol para e a sombra fica nela.
                running: target == null,
                builder: (context, sweep) => TweenAnimationBuilder<double>(
                  tween: Tween(end: target?.toDouble() ?? sweep),
                  duration: still ? Duration.zero : RaliMotion.shadow,
                  curve: RaliMotion.sheetCurve,
                  builder: (context, shown, _) => CustomPaint(
                    painter: SunCourtPainter(
                      ground: ground,
                      hour: shown,
                      cover: true,
                      shadowStrength: 0.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        court.title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: RaliColors.ferro,
                        ),
                      ),
                      Text(
                        court.surface.label,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: RaliColors.ferro,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        freeLabel ?? ' ',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: RaliColors.ferro,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (target != null)
                _HourNumeral(courtId: court.id, hour: target, still: still),
            ],
          ),
        ),
      ],
    );
  }
}

/// O numeral da hora escolhida, que estica quando a sombra fica comprida.
class _HourNumeral extends StatelessWidget {
  const _HourNumeral({
    required this.courtId,
    required this.hour,
    required this.still,
  });

  final String courtId;
  final int hour;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: hour.toDouble()),
        duration: still ? Duration.zero : RaliMotion.shadow,
        curve: RaliMotion.sheetCurve,
        builder: (context, shown, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${hour.toString().padLeft(2, '0')}:00',
              key: ValueKey('numeral-$courtId'),
              style: RaliType.display(
                40,
                wdth: Sun(shown).numeralWidth,
                height: 0.9,
                tracking: -1.2,
                color: RaliColors.ferro,
              ),
            ),
            Text(
              'com ${Sun(hour.toDouble()).lightLabel}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: RaliColors.ferro,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HourChip extends ConsumerWidget {
  const _HourChip({
    required this.court,
    required this.slot,
    required this.status,
    required this.onHover,
  });

  final Court court;
  final SlotRef slot;
  final SlotStatus status;

  /// Mouse entrou (`true`) ou saiu (`false`) de uma hora livre ou escolhida.
  final ValueChanged<bool> onHover;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(
      bookingDraftProvider.select((d) => d.isSelected(slot)),
    );
    final free = status == SlotStatus.free;
    final enabled = free || picked;
    final label = hourLabel(slot.hour);
    final still = MediaQuery.disableAnimationsOf(context);

    final Color bg;
    final Color fg;
    if (picked) {
      bg = RaliColors.sinal;
      fg = Colors.white;
    } else if (free) {
      bg = RaliColors.cal;
      fg = RaliColors.ferro;
    } else {
      bg = RaliColors.cal2;
      fg = RaliColors.textoSuave;
    }
    final shape = CutCornerBorder(
      cut: 8,
      side: free && !picked
          ? const BorderSide(color: RaliColors.ferro, width: 1.5)
          : BorderSide.none,
    );

    return Semantics(
      button: enabled,
      selected: picked,
      enabled: enabled,
      label:
          '${court.title}, ${hourRange(slot.hour)}, '
          '${picked
              ? 'escolhido'
              : free
              ? 'livre'
              : 'ocupado'}',
      child: ExcludeSemantics(
        // A cor desliza para o azul ao escolher.
        child: AnimatedContainer(
          duration: still ? Duration.zero : RaliMotion.press * 2,
          decoration: ShapeDecoration(color: bg, shape: shape),
          child: Material(
            type: MaterialType.transparency,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('slot-${court.id}-${slot.hour}'),
              onTap: enabled
                  ? () => ref.read(bookingDraftProvider.notifier).toggle(slot)
                  : null,
              onHover: enabled ? onHover : null,
              // Hora ocupada fica "na sombra": hachurada, como na régua.
              child: CustomPaint(
                painter: enabled ? null : const _ShadePainter(),
                child: SizedBox(
                  width: 68,
                  height: 44,
                  child: Center(
                    child: Text(
                      label,
                      style:
                          RaliType.display(
                            17,
                            wdth: 100,
                            weight: 700,
                            height: 1,
                            tracking: 0,
                            color: fg,
                          ).copyWith(
                            decoration: enabled
                                ? null
                                : TextDecoration.lineThrough,
                            decorationColor: fg,
                          ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hachura diagonal de uma hora ocupada: a hora "na sombra".
class _ShadePainter extends CustomPainter {
  const _ShadePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = RaliColors.ferro.withValues(alpha: 0.12)
      ..strokeWidth = 2;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var x = -size.height; x < size.width + size.height; x += 8) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height * 0.9, 0),
        p,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShadePainter old) => false;
}

/// Barra do celular com os horários escolhidos e o botão de continuar.
class _SelectionBar extends ConsumerWidget {
  const _SelectionBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final draft = ref.watch(bookingDraftProvider);
    final count = draft.slots.length;
    if (count == 0 && !draft.limitHit) return const SizedBox.shrink();

    return Container(
      color: RaliColors.ferro,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (draft.limitHit)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  'Você já escolheu ${BookingRules.maxBookingsPerClientPerDay} '
                  'horários nesse dia. Remova um para escolher outro.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: RaliPisos.ouro,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  count == 1
                      ? '1 horário escolhido'
                      : '$count horários escolhidos',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: RaliColors.cal,
                  ),
                ),
              ),
              SizedBox(
                width: 150,
                child: FilledButton(
                  onPressed: count == 0
                      ? null
                      : () => showBookingFormSheet(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: RaliColors.sinal,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Continuar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.title, required this.detail, this.action});

  final String title;
  final String detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      color: RaliColors.cal2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            detail,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: RaliColors.textoSuave,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}
