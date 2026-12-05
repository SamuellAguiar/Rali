import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/rali_colors.dart';
import '../../../../core/clock.dart';
import '../../../../core/constants/booking_rules.dart';
import '../../../../core/date_utils.dart';
import '../../../../core/ui/responsive.dart';
import '../../../../core/ui/surface_style.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../booking/application/booking_providers.dart';
import '../../../booking/domain/availability.dart';
import '../../../booking/domain/booking.dart';
import '../../../booking/domain/court.dart';
import '../../../booking/domain/slot_ref.dart';
import '../../../venue/application/venue_providers.dart';
import '../../application/admin_providers.dart';
import '../widgets/admin_sheets.dart';

/// Agenda do proprietário: resumo do dia, próximas reservas e os horários de
/// cada quadra (uma lista por quadra no celular, uma grade no computador).
class AdminDayPage extends ConsumerStatefulWidget {
  const AdminDayPage({super.key});

  @override
  ConsumerState<AdminDayPage> createState() => _AdminDayPageState();
}

class _AdminDayPageState extends ConsumerState<AdminDayPage> {
  /// Dia em exibição; `null` até o usuário escolher outro (então é hoje).
  DateTime? _picked;

  /// Quadra em exibição no celular; `null` até o usuário escolher.
  String? _courtId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final desktop = context.isDesktop;
    final courts = ref.watch(allCourtsProvider).value ?? const <Court>[];
    final availability = ref.watch(availabilityProvider).value;
    final venue = ref.watch(currentVenueProvider).value;
    final now = ref.watch(clockProvider)();
    final blockNotes =
        ref.watch(adminBlockNotesProvider).value ?? const <String, String>{};
    final today = ref.watch(todayProvider);
    final days = ref.watch(bookableDaysProvider);
    // Só os 7 dias mostrados na tela.
    final bookings =
        ref
            .watch(
              adminBookingsInRangeProvider((from: days.first, to: days.last)),
            )
            .value ??
        const <Booking>[];
    final day = _picked ?? today;
    final isToday = day == today;

    final bySlot = {
      for (final b in bookings)
        if (b.isActive) b.slot.id: b,
    };

    // Restantes, livres e bloqueados contam só os horários que ainda vão
    // acontecer. Total e utilização (reservados / não bloqueados) contam o dia
    // inteiro. Só quadras ativas.
    var nRes = 0, nFree = 0, nBlk = 0, nDay = 0, nSlots = 0;
    final perDay = <DateTime, int>{};
    for (final b in bookings) {
      if (b.isActive) perDay[b.slot.date] = (perDay[b.slot.date] ?? 0) + 1;
    }
    if (availability != null) {
      for (final court in courts.where((c) => c.active)) {
        for (final hour in BookingRules.hours) {
          final slot = SlotRef(courtId: court.id, date: day, hour: hour);
          if (availability.isBooked(slot)) {
            nDay++;
            nSlots++;
          } else if (availability.blockOf(slot) == null) {
            nSlots++;
          }
          if (!slot.start.isAfter(now)) continue;
          switch (availability.statusOf(slot, now)) {
            case SlotStatus.booked:
              nRes++;
            case SlotStatus.blocked:
              nBlk++;
            case SlotStatus.free:
              nFree++;
            case SlotStatus.past:
              break;
          }
        }
      }
    }
    final usage = nSlots == 0 ? 0 : (nDay * 100 / nSlots).round();
    final upcoming =
        bookings
            .where(
              (b) =>
                  b.isActive && b.slot.date == day && b.slot.start.isAfter(now),
            )
            .toList()
          ..sort((a, b) => a.slot.hour.compareTo(b.slot.hour));

    final court =
        courts.where((c) => c.id == _courtId).firstOrNull ??
        courts.where((c) => c.active).firstOrNull ??
        courts.firstOrNull;
    final time =
        '${now.hour.toString().padLeft(2, '0')}h'
        '${now.minute.toString().padLeft(2, '0')}';

    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Summary(
              value: nRes,
              label: isToday ? 'reservas\nrestantes' : 'reservas\nno dia',
            ),
            const SizedBox(width: 10),
            _Summary(value: nFree, label: 'horários\nlivres'),
            const SizedBox(width: 10),
            _Summary(value: nBlk, label: 'horários\nbloqueados'),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '${isToday ? 'Hoje' : 'Dia'}: $nDay '
          '${nDay == 1 ? 'reserva' : 'reservas'} · '
          'utilização das quadras $usage%',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: RaliColors.textoNoite,
          ),
        ),
      ],
    );

    final next = _Upcoming(bookings: upcoming.take(5).toList(), courts: courts);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        desktop ? 28 : 20,
        desktop ? 28 : 16,
        desktop ? 28 : 20,
        32,
      ),
      children: [
        MaxWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: _heading(day, today)),
                            const TextSpan(
                              text: '.',
                              style: TextStyle(color: RaliPisos.ouro),
                            ),
                          ],
                        ),
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                  ),
                  if (!desktop)
                    TextButton(
                      onPressed: () =>
                          ref.read(authRepositoryProvider).signOut(),
                      child: const Text('Sair'),
                    ),
                ],
              ),
              Text(
                'Atualizado às $time',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: RaliColors.textoNoite,
                ),
              ),
              const SizedBox(height: 18),
              if (desktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: summary),
                    const SizedBox(width: 24),
                    SizedBox(width: 380, child: next),
                  ],
                )
              else ...[
                summary,
                const SizedBox(height: 18),
                next,
              ],
              if (venue != null && !venue.published)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Material(
                    color: RaliPisos.ouro,
                    child: InkWell(
                      key: const ValueKey('aviso-publicar'),
                      onTap: () => context.go(AppRoutes.adminCourts),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: Text(
                          'Seu espaço ainda não aparece para os clientes. '
                          'Toque aqui para confirmar o e-mail e publicar.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: RaliColors.ferro,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              _DayStrip(
                days: days,
                today: today,
                selected: day,
                counts: perDay,
                onSelected: (d) => setState(() => _picked = d),
              ),
              const SizedBox(height: 18),
              if (courts.isEmpty)
                Text(
                  'Cadastre as quadras na aba Quadras para ver a agenda.',
                  style: theme.textTheme.bodyLarge,
                )
              else if (availability == null || court == null)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (desktop)
                _Board(
                  courts: courts,
                  day: day,
                  availability: availability,
                  bookingsBySlot: bySlot,
                  blockNotes: blockNotes,
                  now: now,
                )
              else ...[
                SizedBox(
                  height: 48,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: courts.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, i) => _CourtChip(
                      court: courts[i],
                      selected: courts[i].id == court.id,
                      onTap: () => setState(() => _courtId = courts[i].id),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _HourList(
                  court: court,
                  day: day,
                  availability: availability,
                  bookingsBySlot: bySlot,
                  blockNotes: blockNotes,
                  now: now,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// `Hoje, sáb 31`, `Amanhã, dom 1` ou `Terça, 3`.
  static String _heading(DateTime day, DateTime today) {
    final short = '${weekdayShort(day).toLowerCase()} ${day.day}';
    return switch (day.difference(today).inDays) {
      0 => 'Hoje, $short',
      1 => 'Amanhã, $short',
      _ => '${_capitalized(weekdayLong(day))}, ${day.day}',
    };
  }

  static String _capitalized(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

/// Os 7 dias reserváveis, com o número de reservas ativas de cada um.
class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.days,
    required this.today,
    required this.selected,
    required this.counts,
    required this.onSelected,
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime selected;
  final Map<DateTime, int> counts;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      label: 'Escolher o dia',
      child: Row(
        children: [
          for (final (i, d) in days.indexed) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(child: _buildDay(theme, d)),
          ],
        ],
      ),
    );
  }

  Widget _buildDay(ThemeData theme, DateTime d) {
    final isSelected = d == selected;
    final count = counts[d] ?? 0;
    final textColor = isSelected ? RaliColors.ferro : RaliColors.giz;
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${relativeWeekday(d, today)} ${d.day}, '
          '$count ${count == 1 ? 'reserva' : 'reservas'}',
      child: Material(
        color: isSelected ? RaliColors.giz : RaliColors.ferro2,
        child: InkWell(
          key: ValueKey('dia-${dateKey(d)}'),
          onTap: () => onSelected(d),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: ExcludeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    relativeWeekday(d, today),
                    maxLines: 1,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: textColor,
                    ),
                  ),
                  Text(
                    '${d.day}',
                    style: RaliType.display(
                      20,
                      wdth: 100,
                      height: 1.05,
                      tracking: 0,
                      color: textColor,
                    ),
                  ),
                  Text(
                    count == 0 ? '·' : '$count',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: textColor.withValues(alpha: count == 0 ? 0.4 : 1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Semantics(
        label: '$value ${label.replaceAll('\n', ' ')}',
        child: ExcludeSemantics(
          child: Container(
            color: RaliColors.ferro2,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$value',
                  style: RaliType.display(
                    40,
                    wdth: 96,
                    height: 0.95,
                    color: RaliColors.giz,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: RaliColors.textoNoite,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// As próximas reservas do dia, de todas as quadras.
class _Upcoming extends StatelessWidget {
  const _Upcoming({required this.bookings, required this.courts});

  final List<Booking> bookings;
  final List<Court> courts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: RaliColors.ferro2,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Próximas reservas',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          if (bookings.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'Nenhuma reserva para as próximas horas deste dia.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: RaliColors.textoNoite,
                ),
              ),
            ),
          for (final b in bookings)
            InkWell(
              onTap: () => showBookingSheet(context, b),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 52,
                      child: Text(
                        hourLabel(b.slot.hour),
                        style: RaliType.display(
                          20,
                          wdth: 92,
                          height: 1,
                          color: RaliColors.giz,
                        ),
                      ),
                    ),
                    Container(width: 10, height: 10, color: b.surface.color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${b.clientName} · ${b.courtName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CourtChip extends StatelessWidget {
  const _CourtChip({
    required this.court,
    required this.selected,
    required this.onTap,
  });

  final Court court;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: court.active ? court.title : '${court.title}, desativada',
      child: Opacity(
        opacity: court.active ? 1 : 0.5,
        child: Material(
          color: selected ? court.surface.color : RaliColors.ferro2,
          child: InkWell(
            onTap: onTap,
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      color: selected ? RaliColors.ferro : court.surface.color,
                    ),
                    const SizedBox(width: 9),
                    Text(
                      court.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: selected ? RaliColors.ferro : RaliColors.giz,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Estado de uma hora de uma quadra.
class _HourInfo {
  const _HourInfo({
    required this.slot,
    required this.status,
    this.booking,
    this.reason = '',
  });

  final SlotRef slot;
  final SlotStatus status;
  final Booking? booking;
  final String reason;

  int get hour => slot.hour;
}

_HourInfo _infoOf({
  required Court court,
  required DateTime day,
  required int hour,
  required Availability availability,
  required Map<String, Booking> bookingsBySlot,
  required Map<String, String> blockNotes,
  required DateTime now,
}) {
  final slot = SlotRef(courtId: court.id, date: day, hour: hour);
  return _HourInfo(
    slot: slot,
    status: availability.statusOf(slot, now),
    booking: bookingsBySlot[slot.id],
    reason: blockNotes[slot.id] ?? '',
  );
}

/// Toque numa hora: ver a reserva, desbloquear ou bloquear.
VoidCallback? _actionOf(BuildContext context, Court court, _HourInfo i) {
  if (!court.active) return null;
  return switch (i.status) {
    SlotStatus.booked =>
      i.booking == null ? null : () => showBookingSheet(context, i.booking!),
    SlotStatus.blocked => () => showUnblockSheet(
      context,
      court,
      i.slot,
      i.reason,
    ),
    SlotStatus.free => () => showBlockSheet(context, court, i.slot),
    SlotStatus.past => null,
  };
}

String _semanticsOf(Court court, _HourInfo i) {
  final base = '${court.title}, ${hourLabel(i.hour)}';
  if (!court.active) return '$base, quadra desativada';
  return switch (i.status) {
    SlotStatus.booked =>
      '$base, reservado por ${i.booking?.clientName ?? 'cliente'}',
    SlotStatus.blocked => '$base, bloqueado. Toque para desbloquear',
    SlotStatus.past => '$base, já passou',
    SlotStatus.free => '$base, livre. Toque para bloquear',
  };
}

({String title, String detail}) _textOf(_HourInfo i) => switch (i.status) {
  SlotStatus.booked => (
    title: i.booking?.clientName ?? 'Reservado',
    detail: i.booking?.code ?? '',
  ),
  SlotStatus.blocked => (
    title: 'Bloqueio',
    detail: i.reason.isEmpty ? 'Sem motivo informado' : i.reason,
  ),
  SlotStatus.free => (title: 'Livre', detail: 'Toque para bloquear'),
  SlotStatus.past => (title: 'Já passou', detail: ''),
};

/// Celular: as 15 horas de uma quadra, uma por linha.
class _HourList extends StatelessWidget {
  const _HourList({
    required this.court,
    required this.day,
    required this.availability,
    required this.bookingsBySlot,
    required this.blockNotes,
    required this.now,
  });

  final Court court;
  final DateTime day;
  final Availability availability;
  final Map<String, Booking> bookingsBySlot;
  final Map<String, String> blockNotes;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!court.active) {
      return Text(
        'Quadra desativada: ela não aparece para os clientes. Ative em '
        'Quadras.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: RaliColors.textoNoite,
        ),
      );
    }
    // Horas livres que já passaram não interessam mais.
    final infos = [
      for (final hour in BookingRules.hours)
        _infoOf(
          court: court,
          day: day,
          hour: hour,
          availability: availability,
          bookingsBySlot: bookingsBySlot,
          blockNotes: blockNotes,
          now: now,
        ),
    ].where((i) => i.status != SlotStatus.past).toList();
    if (infos.isEmpty) {
      return Text(
        'Não há mais horários neste dia.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: RaliColors.textoNoite,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final info in infos) _HourRow(court: court, info: info)],
    );
  }
}

class _HourRow extends StatelessWidget {
  const _HourRow({required this.court, required this.info});

  final Court court;
  final _HourInfo info;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = _textOf(info);
    final booked = info.status == SlotStatus.booked;
    final blocked = info.status == SlotStatus.blocked;
    final past = info.status == SlotStatus.past;
    final onTap = _actionOf(context, court, info);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: onTap != null,
        label: _semanticsOf(court, info),
        child: Material(
          color: booked
              ? court.surface.color
              : blocked
              ? RaliColors.ferro3
              : RaliColors.ferro2,
          child: InkWell(
            key: ValueKey('hora-${court.id}-${info.hour}'),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: past ? 0.45 : 1,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 58,
                          child: Text(
                            hourLabel(info.hour),
                            style: RaliType.display(
                              22,
                              wdth: 92,
                              height: 1,
                              color: booked ? RaliColors.ferro : RaliColors.giz,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                text.title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: booked
                                      ? RaliColors.ferro
                                      : RaliColors.giz,
                                ),
                              ),
                              if (text.detail.isNotEmpty)
                                Text(
                                  text.detail,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: booked
                                        ? RaliColors.ferro
                                        : RaliColors.textoNoite,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (onTap != null)
                          Icon(
                            Icons.chevron_right,
                            color: booked
                                ? RaliColors.ferro
                                : RaliColors.textoNoite,
                          ),
                      ],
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

/// Computador: grade com as horas nas linhas e as quadras nas colunas.
class _Board extends StatelessWidget {
  const _Board({
    required this.courts,
    required this.day,
    required this.availability,
    required this.bookingsBySlot,
    required this.blockNotes,
    required this.now,
  });

  final List<Court> courts;
  final DateTime day;
  final Availability availability;
  final Map<String, Booking> bookingsBySlot;
  final Map<String, String> blockNotes;
  final DateTime now;

  static const _hourColumn = 64.0;
  static const _minColumn = 170.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final needed = _hourColumn + courts.length * _minColumn;
        final width = needed > constraints.maxWidth
            ? needed
            : constraints.maxWidth;
        final board = SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const SizedBox(width: _hourColumn),
                  for (final court in courts)
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.only(left: 4, bottom: 4),
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                        color: court.active
                            ? court.surface.color
                            : RaliColors.ferro3,
                        child: Text(
                          court.active
                              ? court.title
                              : '${court.title} (fechada)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: court.active
                                ? RaliColors.ferro
                                : RaliColors.textoNoite,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              for (final hour in BookingRules.hours)
                Row(
                  children: [
                    SizedBox(
                      width: _hourColumn,
                      child: Text(
                        hourLabel(hour),
                        style: RaliType.display(
                          18,
                          wdth: 92,
                          height: 1,
                          color: RaliColors.giz,
                        ),
                      ),
                    ),
                    for (final court in courts)
                      Expanded(
                        child: _BoardCell(
                          court: court,
                          info: _infoOf(
                            court: court,
                            day: day,
                            hour: hour,
                            availability: availability,
                            bookingsBySlot: bookingsBySlot,
                            blockNotes: blockNotes,
                            now: now,
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        );
        if (width == constraints.maxWidth) return board;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: board,
        );
      },
    );
  }
}

class _BoardCell extends StatelessWidget {
  const _BoardCell({required this.court, required this.info});

  final Court court;
  final _HourInfo info;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = _textOf(info);
    final booked = court.active && info.status == SlotStatus.booked;
    final blocked = court.active && info.status == SlotStatus.blocked;
    final dim = !court.active || info.status == SlotStatus.past;
    final onTap = _actionOf(context, court, info);

    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 4),
      child: Semantics(
        button: onTap != null,
        label: _semanticsOf(court, info),
        child: Material(
          color: booked
              ? court.surface.color
              : blocked
              ? RaliColors.ferro3
              : RaliColors.ferro2,
          child: InkWell(
            key: ValueKey('hora-${court.id}-${info.hour}'),
            onTap: onTap,
            child: SizedBox(
              height: 48,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: dim ? 0.4 : 1,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        !court.active || info.status == SlotStatus.past
                            ? ''
                            : info.status == SlotStatus.free
                            ? 'Livre'
                            : text.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: booked || blocked
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: booked
                              ? RaliColors.ferro
                              : info.status == SlotStatus.free
                              ? RaliColors.textoNoite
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
      ),
    );
  }
}
