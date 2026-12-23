import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';

enum CalendarViewMode {
  month('Mes'),
  week('Semana'),
  day('Día');

  const CalendarViewMode(this.label);
  final String label;
}

/// Representa una ocurrencia concreta (única o expandida desde una regla recurrente)
/// de un [CalendarItem] en hora local para pintarse en las vistas del calendario.
class CalendarOccurrence {
  const CalendarOccurrence({
    required this.item,
    required this.start,
    required this.end,
  });

  final CalendarItem item;
  final DateTime start;
  final DateTime end;

  bool get isTask => item.type == 'task';
  bool get isEvent => item.type == 'event';
  bool get isAllDay => item.allDay;
  Color get color => Color(item.color);

  Duration get duration => end.difference(start);
}

/// Bloque genérico de horario para reutilizar la cuadrícula semanal tanto en la
/// Vista Semanal del Calendario como en el Horario Semanal Estándar (Día 3).
class TimeGridBlock {
  const TimeGridBlock({
    required this.id,
    required this.dayIndex,
    required this.startMinute,
    required this.endMinute,
    required this.title,
    required this.color,
    this.subtitle,
    this.isTask = false,
    this.isCompleted = false,
    this.onTap,
    this.onToggleCompleted,
  });

  final String id;

  /// Índice de columna: 0..6 (en vista semanal) o 0 (en vista diaria).
  final int dayIndex;

  /// Minuto del día [0..1439].
  final int startMinute;

  /// Minuto del día [1..1440].
  final int endMinute;

  final String title;
  final Color color;
  final String? subtitle;
  final bool isTask;
  final bool isCompleted;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onToggleCompleted;
}

/// Colores efectivos resueltos para el calendario (personalizados o del tema).
class ResolvedCalendarColors {
  const ResolvedCalendarColors({
    required this.textColor,
    required this.numberColor,
    required this.gridLineColor,
    this.customTextColor,
    this.customNumberColor,
    this.customGridLineColor,
  });

  final Color textColor;
  final Color numberColor;
  final Color gridLineColor;

  final Color? customTextColor;
  final Color? customNumberColor;
  final Color? customGridLineColor;

  bool get hasCustomColors =>
      customTextColor != null ||
      customNumberColor != null ||
      customGridLineColor != null;

  factory ResolvedCalendarColors.fromThemeAndSettings(
    ThemeData theme,
    CalendarStyleSetting? settings,
  ) {
    final cs = theme.colorScheme;
    final customText =
        settings?.textColor != null ? Color(settings!.textColor!) : null;
    final customNumber =
        settings?.numberColor != null ? Color(settings!.numberColor!) : null;
    final customGrid = settings?.gridLineColor != null
        ? Color(settings!.gridLineColor!)
        : null;

    return ResolvedCalendarColors(
      textColor: customText ?? cs.onSurface,
      numberColor: customNumber ?? cs.onSurface,
      gridLineColor: customGrid ?? cs.outlineVariant.withValues(alpha: 0.55),
      customTextColor: customText,
      customNumberColor: customNumber,
      customGridLineColor: customGrid,
    );
  }
}
