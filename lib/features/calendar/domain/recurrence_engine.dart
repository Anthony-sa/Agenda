import '../../../core/database/app_database.dart';
import 'calendar_models.dart';

class CalendarDateUtils {
  static const List<String> weekdayShortLabels = [
    'Lun',
    'Mar',
    'Mié',
    'Jue',
    'Vie',
    'Sáb',
    'Dom',
  ];

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String toDateKey(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Lunes de la semana que contiene a [date].
  static DateTime startOfWeek(DateTime date) {
    final d = dateOnly(date);
    return d.subtract(Duration(days: d.weekday - DateTime.monday));
  }

  /// Devuelve los 7 días (lunes..domingo) de la semana de [date].
  static List<DateTime> daysOfWeek(DateTime date) {
    final monday = startOfWeek(date);
    return List.generate(7, (i) => monday.add(Duration(days: i)));
  }

  /// Devuelve las celdas de la cuadrícula mensual (42 días = 6 filas x 7 columnas)
  /// comenzando en lunes, igual que Google Calendar.
  static List<DateTime> monthGridDays(DateTime month) {
    final firstOfMonth = DateTime(month.year, month.month, 1);
    final leadingDays = firstOfMonth.weekday - DateTime.monday;
    final gridStart = firstOfMonth.subtract(Duration(days: leadingDays));
    return List.generate(42, (i) => gridStart.add(Duration(days: i)));
  }

  /// Suma [months] preservando el día del mes o ajustándolo al último día válido
  /// (por ejemplo: 31 enero + 1 mes -> 28/29 febrero).
  static DateTime addMonthsClamped(DateTime base, int months) {
    final totalMonths = (base.year * 12 + (base.month - 1)) + months;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = (totalMonths % 12) + 1;
    final daysInTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    final targetDay =
        base.day > daysInTargetMonth ? daysInTargetMonth : base.day;
    return DateTime(
      targetYear,
      targetMonth,
      targetDay,
      base.hour,
      base.minute,
      base.second,
      base.millisecond,
    );
  }
}

/// Motor de expansión de recurrencias (diaria, semanal, mensual) para un rango
/// visible `[rangeStart, rangeEnd]` (ambos inclusive a nivel de fecha local).
class CalendarRecurrenceEngine {
  static List<CalendarOccurrence> expandItems(
    List<CalendarItem> items, {
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) {
    final startBoundary = CalendarDateUtils.dateOnly(rangeStart);
    final endBoundary = DateTime(
      rangeEnd.year,
      rangeEnd.month,
      rangeEnd.day,
      23,
      59,
      59,
      999,
    );

    final result = <CalendarOccurrence>[];

    for (final item in items) {
      if (item.deletedAt != null) continue;
      result.addAll(_expandSingle(item, startBoundary, endBoundary));
    }

    result.sort((a, b) {
      if (a.isAllDay != b.isAllDay) return a.isAllDay ? -1 : 1;
      return a.start.compareTo(b.start);
    });

    return result;
  }

  static List<CalendarOccurrence> _expandSingle(
    CalendarItem item,
    DateTime rangeStart,
    DateTime rangeEnd,
  ) {
    final baseStart =
        DateTime.fromMillisecondsSinceEpoch(item.startAt, isUtc: true)
            .toLocal();
    final rawDuration = item.endAt != null
        ? Duration(milliseconds: item.endAt! - item.startAt)
        : const Duration(hours: 1);
    final duration = rawDuration.isNegative || rawDuration == Duration.zero
        ? const Duration(minutes: 30)
        : rawDuration;

    final rule = item.recurrenceType;
    final interval = item.recurrenceInterval < 1 ? 1 : item.recurrenceInterval;
    final until = item.recurrenceUntil != null
        ? DateTime.fromMillisecondsSinceEpoch(
            item.recurrenceUntil!,
            isUtc: true,
          ).toLocal()
        : null;

    if (rule == 'none') {
      final baseEnd = baseStart.add(duration);
      if (_overlaps(baseStart, baseEnd, rangeStart, rangeEnd)) {
        return [CalendarOccurrence(item: item, start: baseStart, end: baseEnd)];
      }
      return const [];
    }

    final effectiveLimit =
        (until != null && until.isBefore(rangeEnd)) ? until : rangeEnd;
    if (baseStart.isAfter(effectiveLimit)) {
      return const [];
    }

    final occurrences = <CalendarOccurrence>[];
    var step = 0;

    // Salto inicial eficiente para eventos antiguos recurrentes.
    if (baseStart.isBefore(rangeStart)) {
      switch (rule) {
        case 'daily':
          final diffDays = rangeStart.difference(baseStart).inDays;
          step = (diffDays ~/ interval) - 1;
          if (step < 0) step = 0;
        case 'weekly':
          final diffDays = rangeStart.difference(baseStart).inDays;
          step = (diffDays ~/ (7 * interval)) - 1;
          if (step < 0) step = 0;
        case 'monthly':
          final diffMonths = (rangeStart.year - baseStart.year) * 12 +
              (rangeStart.month - baseStart.month);
          step = (diffMonths ~/ interval) - 1;
          if (step < 0) step = 0;
      }
    }

    const maxIterations = 500;
    for (var i = 0; i < maxIterations; i++) {
      final currentStart = _advance(baseStart, rule, step * interval);
      if (currentStart.isAfter(effectiveLimit)) break;

      final currentEnd = currentStart.add(duration);
      if (_overlaps(currentStart, currentEnd, rangeStart, rangeEnd)) {
        occurrences.add(
          CalendarOccurrence(
            item: item,
            start: currentStart,
            end: currentEnd,
          ),
        );
      }
      step++;
    }

    return occurrences;
  }

  static DateTime _advance(DateTime base, String rule, int offset) {
    if (offset == 0) return base;
    switch (rule) {
      case 'daily':
        return DateTime(
          base.year,
          base.month,
          base.day + offset,
          base.hour,
          base.minute,
          base.second,
          base.millisecond,
        );
      case 'weekly':
        return DateTime(
          base.year,
          base.month,
          base.day + (offset * 7),
          base.hour,
          base.minute,
          base.second,
          base.millisecond,
        );
      case 'monthly':
        return CalendarDateUtils.addMonthsClamped(base, offset);
      default:
        return base;
    }
  }

  static bool _overlaps(
    DateTime start,
    DateTime end,
    DateTime rangeStart,
    DateTime rangeEnd,
  ) {
    return !end.isBefore(rangeStart) && !start.isAfter(rangeEnd);
  }

  /// Agrupa ocurrencias por clave de fecha `YYYY-MM-DD` dentro de la lista de días.
  static Map<String, List<CalendarOccurrence>> groupByDateKey(
    List<CalendarOccurrence> occurrences,
    List<DateTime> days,
  ) {
    final map = <String, List<CalendarOccurrence>>{
      for (final d in days) CalendarDateUtils.toDateKey(d): [],
    };
    for (final occ in occurrences) {
      final occStartDay = CalendarDateUtils.dateOnly(occ.start);
      final occEndAdjusted = occ.end.isAfter(occ.start)
          ? occ.end.subtract(const Duration(milliseconds: 1))
          : occ.start;
      final occEndDay = CalendarDateUtils.dateOnly(occEndAdjusted);

      for (final d in days) {
        final dayOnly = CalendarDateUtils.dateOnly(d);
        if (!dayOnly.isBefore(occStartDay) && !dayOnly.isAfter(occEndDay)) {
          map[CalendarDateUtils.toDateKey(d)]!.add(occ);
        }
      }
    }
    return map;
  }
}
