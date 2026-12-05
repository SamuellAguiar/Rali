/// Datas de reserva são sempre "só a data" no fuso do aparelho (sem hora).
DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

String _two(int value) => value.toString().padLeft(2, '0');

/// `2026-11-03`: formato gravado no banco.
String dateKey(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${_two(value.month)}-${_two(value.day)}';

DateTime parseDateKey(String key) {
  final parts = key.split('-');
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

const _weekdays = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
const _weekdaysLong = [
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];
const _months = [
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];
const _monthsLong = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

String weekdayShort(DateTime value) => _weekdays[value.weekday - 1];

String weekdayLong(DateTime value) => _weekdaysLong[value.weekday - 1];

String monthShort(DateTime value) => _months[value.month - 1];

/// `Ter 3 nov`
String formatDayShort(DateTime value) =>
    '${weekdayShort(value)} ${value.day} ${monthShort(value)}';

/// `sábado, 31 de outubro`
String formatDayLong(DateTime value) =>
    '${weekdayLong(value)}, ${value.day} de ${_monthsLong[value.month - 1]}';

/// `31/10/2026`
String formatDate(DateTime value) =>
    '${_two(value.day)}/${_two(value.month)}/${value.year}';

/// `31/10`
String formatDayMonth(DateTime value) =>
    '${_two(value.day)}/${_two(value.month)}';

/// `16h`
String hourLabel(int hour) => '${_two(hour)}h';

String hourRange(int hour) => '${_two(hour)}:00–${_two(hour + 1)}:00';

/// `Hoje` quando [day] é o mesmo dia de [today]; senão o dia da semana.
String relativeWeekday(DateTime day, DateTime today) =>
    dateOnly(day) == dateOnly(today) ? 'Hoje' : weekdayShort(day);
