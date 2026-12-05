import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/rali_colors.dart';
import '../../../../core/app_links.dart';
import '../../../../core/date_utils.dart';
import '../../../../core/ui/phone_formatter.dart';
import '../../../../core/ui/responsive.dart';
import '../../../../core/ui/surface_style.dart';
import '../../../booking/application/booking_providers.dart';
import '../../../booking/domain/booking.dart';
import '../../../booking/domain/court.dart';
import '../../../venue/application/venue_providers.dart';
import '../../application/admin_providers.dart';
import '../../domain/booking_report.dart';
import '../widgets/admin_sheets.dart';

enum _Status { all, active, cancelled }

enum _Period { all, today, week, custom }

/// Reservas com filtros (período, quadra, cliente e status), agrupadas por dia,
/// e o relatório das locações filtradas.
class AdminBookingsPage extends ConsumerStatefulWidget {
  const AdminBookingsPage({super.key});

  @override
  ConsumerState<AdminBookingsPage> createState() => _AdminBookingsPageState();
}

class _AdminBookingsPageState extends ConsumerState<AdminBookingsPage> {
  _Status _status = _Status.all;
  _Period _period = _Period.all;
  DateTimeRange? _range;
  String? _courtId;
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasFilters =>
      _status != _Status.all ||
      _period != _Period.all ||
      _courtId != null ||
      _query.trim().isNotEmpty;

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _status = _Status.all;
      _period = _Period.all;
      _range = null;
      _courtId = null;
      _query = '';
    });
  }

  bool _matches(Booking b, DateTime today) {
    switch (_status) {
      case _Status.active:
        if (!b.isActive) return false;
      case _Status.cancelled:
        if (b.isActive) return false;
      case _Status.all:
        break;
    }
    switch (_period) {
      case _Period.today:
        if (b.slot.date != today) return false;
      case _Period.week:
        if (b.slot.date.isBefore(today) ||
            b.slot.date.isAfter(today.add(const Duration(days: 6)))) {
          return false;
        }
      case _Period.custom:
        final range = _range;
        if (range != null &&
            (b.slot.date.isBefore(range.start) ||
                b.slot.date.isAfter(range.end))) {
          return false;
        }
      case _Period.all:
        break;
    }
    if (_courtId != null && b.slot.courtId != _courtId) return false;
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final digits = q.replaceAll(RegExp(r'\D'), '');
      final inName = b.clientName.toLowerCase().contains(q);
      final inCode = b.code.toLowerCase().contains(q);
      final inPhone = digits.isNotEmpty && b.clientPhone.contains(digits);
      if (!inName && !inCode && !inPhone) return false;
    }
    return true;
  }

  Future<void> _pickRange(DateTime today) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 2),
      lastDate: DateTime(today.year + 2, 12, 31),
      initialDateRange: _range,
      currentDate: today,
      helpText: 'Período do relatório',
      saveText: 'Aplicar',
    );
    if (picked == null) return;
    setState(() {
      _range = DateTimeRange(
        start: dateOnly(picked.start),
        end: dateOnly(picked.end),
      );
      _period = _Period.custom;
    });
  }

  Future<void> _copyVenueLink() async {
    final venue = ref.read(currentVenueProvider).value;
    if (venue == null) return;
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: AppLinks.venue(venue.id)));
      message = 'Link copiado. Envie para os seus clientes.';
    } on Exception {
      message = 'Não foi possível copiar o link.';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bookings = ref.watch(adminBookingsProvider);
    final courts = ref.watch(allCourtsProvider).value ?? const <Court>[];
    final today = ref.watch(todayProvider);
    // Mantém o provedor carregado para o botão de copiar o link.
    ref.watch(currentVenueProvider);

    final filters = <Widget>[
      Semantics(
        header: true,
        child: Text.rich(
          const TextSpan(
            children: [
              TextSpan(text: 'Reservas'),
              TextSpan(
                text: '.',
                style: TextStyle(color: RaliPisos.ouro),
              ),
            ],
          ),
          style: theme.textTheme.headlineLarge,
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _searchController,
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          labelText: 'Buscar cliente',
          hintText: 'Nome, telefone ou código',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Limpar a busca',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                ),
        ),
      ),
      const SizedBox(height: 12),
      _Segmented<_Status>(
        label: 'Status',
        value: _status,
        options: const {
          _Status.all: 'Todas',
          _Status.active: 'Ativas',
          _Status.cancelled: 'Canceladas',
        },
        onSelected: (v) => setState(() => _status = v),
      ),
      const SizedBox(height: 8),
      _ChipRow<_Period>(
        label: 'Período',
        value: _period,
        options: {
          _Period.all: 'Todo o período',
          _Period.today: 'Hoje',
          _Period.week: '7 dias',
          _Period.custom: _range == null
              ? 'Escolher período'
              : '${formatDayMonth(_range!.start)} a ${formatDayMonth(_range!.end)}',
        },
        // Já tem um período escolhido e ele não está em uso: só volta a usá-lo.
        // Tocar de novo no período em uso abre o seletor para trocá-lo.
        onSelected: (v) =>
            v == _Period.custom && (_range == null || _period == _Period.custom)
            ? _pickRange(today)
            : setState(() => _period = v),
      ),
      if (courts.length > 1) ...[
        const SizedBox(height: 6),
        _ChipRow<String?>(
          scroll: true,
          label: 'Quadra',
          value: _courtId,
          options: {null: 'Todas', for (final c in courts) c.id: c.name},
          onSelected: (v) => setState(() => _courtId = v),
        ),
      ],
    ];

    Widget? report;
    final Widget results;
    final all = bookings.value;
    if (all == null) {
      results = bookings.hasError
          ? const _EmptyState(
              title: 'Não foi possível carregar as reservas.',
              detail: 'Verifique sua conexão e tente de novo.',
            )
          : const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            );
    } else {
      final list = all.where((b) => _matches(b, today)).toList();
      if (all.isEmpty) {
        results = _EmptyState(
          title: 'Ainda não há reservas.',
          detail:
              'Quando um cliente reservar, ela aparece aqui. Envie o '
              'link do seu espaço para começar.',
          action: FilledButton(
            onPressed: _copyVenueLink,
            child: const Text('Copiar link do espaço'),
          ),
        );
      } else if (list.isEmpty) {
        results = _EmptyState(
          title: 'Nenhuma reserva com esses filtros.',
          detail: 'Tente outro período, quadra ou nome.',
          action: OutlinedButton(
            onPressed: _clearFilters,
            child: const Text('Limpar filtros'),
          ),
        );
      } else {
        report = _ReportPanel(report: BookingReport(list));
        results = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DayGroups(bookings: list, today: today),
            if (_hasFilters)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _clearFilters,
                  child: const Text('Limpar filtros'),
                ),
              ),
          ],
        );
      }
    }

    if (context.isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 400,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(28, 28, 20, 32),
              children: [
                ...filters,
                if (report != null) ...[const SizedBox(height: 20), report],
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 34, 28, 32),
              children: [MaxWidth(width: 820, child: results)],
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 32),
      children: [
        ...filters,
        const SizedBox(height: 18),
        if (report != null) ...[report, const SizedBox(height: 20)],
        results,
      ],
    );
  }
}

/// Relatório das locações filtradas: totais, por quadra e a planilha com os
/// clientes.
class _ReportPanel extends StatelessWidget {
  const _ReportPanel({required this.report});

  final BookingReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byCourt = report.byCourt
        .map((e) => '${e.court} ${e.count}')
        .join(' · ');
    return Container(
      key: const ValueKey('relatorio'),
      color: RaliColors.ferro2,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              '${report.rentals} ${report.rentals == 1 ? 'locação' : 'locações'}',
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            [
              '${report.clients} ${report.clients == 1 ? 'cliente' : 'clientes'}',
              '${report.cancelled} ${report.cancelled == 1 ? 'cancelada' : 'canceladas'}',
              if (byCourt.isNotEmpty) byCourt,
            ].join(' · '),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: RaliColors.textoNoite,
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
              minimumSize: const Size(0, 44),
            ),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              String message;
              try {
                await Clipboard.setData(ClipboardData(text: report.toCsv()));
                message = 'Relatório copiado. Cole numa planilha.';
              } on Exception {
                message = 'Não foi possível copiar o relatório.';
              }
              messenger.showSnackBar(SnackBar(content: Text(message)));
            },
            child: const Text('Copiar relatório'),
          ),
        ],
      ),
    );
  }
}

/// Reservas agrupadas por dia: primeiro de hoje em diante, depois as
/// anteriores (da mais recente para a mais antiga).
class _DayGroups extends StatelessWidget {
  const _DayGroups({required this.bookings, required this.today});

  final List<Booking> bookings;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final byDay = <DateTime, List<Booking>>{};
    for (final b in bookings) {
      byDay.putIfAbsent(b.slot.date, () => []).add(b);
    }
    final days = byDay.keys.toList();
    final upcoming = days.where((d) => !d.isBefore(today)).toList()..sort();
    final past = days.where((d) => d.isBefore(today)).toList()
      ..sort((a, b) => b.compareTo(a));

    List<Booking> sorted(DateTime day) =>
        [...byDay[day]!]..sort((a, b) => a.slot.hour.compareTo(b.slot.hour));

    final children = <Widget>[];
    for (final day in upcoming) {
      children.add(_DaySection(day: day, today: today, bookings: sorted(day)));
    }
    if (past.isNotEmpty) {
      if (upcoming.isNotEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              children: [
                Text(
                  'Anteriores',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: RaliColors.textoNoite),
                ),
                const SizedBox(width: 10),
                const Expanded(child: Divider(height: 1)),
              ],
            ),
          ),
        );
      }
      for (final day in past) {
        children.add(
          _DaySection(
            day: day,
            today: today,
            bookings: sorted(day),
            isPast: true,
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _DaySection extends StatelessWidget {
  const _DaySection({
    required this.day,
    required this.today,
    required this.bookings,
    this.isPast = false,
  });

  final DateTime day;
  final DateTime today;
  final List<Booking> bookings;
  final bool isPast;

  static String titleOf(DateTime day, DateTime today) {
    final diff = day.difference(today).inDays;
    final short = formatDayShort(day);
    return switch (diff) {
      0 => 'Hoje · $short',
      1 => 'Amanhã · $short',
      -1 => 'Ontem · $short',
      _ => short,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = bookings.where((b) => b.isActive).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      titleOf(day, today),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Text(
                  '$active ${active == 1 ? 'reserva' : 'reservas'}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: RaliColors.textoNoite,
                  ),
                ),
              ],
            ),
          ),
          Container(
            color: RaliColors.ferro2,
            child: Column(
              children: [
                for (final (i, b) in bookings.indexed) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  _BookingRow(booking: b),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Linha de uma reserva na lista.
class _BookingRow extends StatelessWidget {
  const _BookingRow({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = booking.isActive;
    final muted = active ? RaliColors.giz : RaliColors.textoNoite;
    return Semantics(
      button: true,
      label:
          '${formatDayShort(booking.slot.date)} ${hourRange(booking.slot.hour)}, '
          '${booking.clientName}, ${booking.courtTitle}, '
          '${active ? 'ativa' : 'cancelada'}',
      child: InkWell(
        onTap: () => showBookingSheet(context, booking),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: ExcludeSemantics(
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Text(
                      hourLabel(booking.slot.hour),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: muted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(right: 12),
                    color: booking.surface.color.withValues(
                      alpha: active ? 1 : 0.4,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${booking.clientName} · ${booking.courtName}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: muted,
                            decoration: active
                                ? null
                                : TextDecoration.lineThrough,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${PhoneTextFormatter.format(booking.clientPhone)} · ${booking.code}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: RaliColors.textoNoite,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!active)
                    Container(
                      color: RaliColors.ferro3,
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      child: Text(
                        'Cancelada',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: RaliColors.textoNoite,
                        ),
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: Icon(
                        Icons.chevron_right,
                        color: RaliColors.textoNoite,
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.detail, this.action});

  final String title;
  final String detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: RaliColors.ferro2,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            detail,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: RaliColors.textoNoite,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

class _Segmented<T> extends StatelessWidget {
  const _Segmented({
    required this.label,
    required this.value,
    required this.options,
    required this.onSelected,
  });

  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: label,
      child: Container(
        color: RaliColors.ferro2,
        child: Row(
          children: [
            for (final entry in options.entries)
              Expanded(
                child: _Choice(
                  text: entry.value,
                  selected: entry.key == value,
                  onTap: () => onSelected(entry.key),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChipRow<T> extends StatelessWidget {
  const _ChipRow({
    this.scroll = false,
    required this.label,
    required this.value,
    required this.options,
    required this.onSelected,
  });

  /// Rola na horizontal em vez de quebrar linha.
  final bool scroll;
  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final entry in options.entries)
        _Choice(
          text: entry.value,
          selected: entry.key == value,
          onTap: () => onSelected(entry.key),
          fill: RaliColors.ferro2,
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
    ];
    return Semantics(
      container: true,
      label: label,
      child: !scroll
          ? Wrap(spacing: 4, runSpacing: 4, children: chips)
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final chip in chips) ...[chip, const SizedBox(width: 4)],
                ],
              ),
            ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.text,
    required this.selected,
    required this.onTap,
    this.fill = Colors.transparent,
    this.padding = EdgeInsets.zero,
  });

  final String text;
  final bool selected;
  final VoidCallback onTap;
  final Color fill;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: text,
      child: Material(
        color: selected ? RaliColors.giz : fill,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: padding,
              child: Center(
                widthFactor: 1,
                child: ExcludeSemantics(
                  child: Text(
                    text,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: selected ? RaliColors.ferro : RaliColors.giz,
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
