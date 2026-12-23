import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/calendar_models.dart';
import '../../domain/recurrence_engine.dart';
import '../calendar_providers.dart';

class CalendarMonthView extends StatelessWidget {
  const CalendarMonthView({
    super.key,
    required this.focusedMonth,
    required this.selectedDate,
    required this.occurrencesByDay,
    required this.dayBackgrounds,
    required this.cellMediaDir,
    required this.colors,
    required this.onSelectDate,
    required this.onLongPressDate,
    required this.onTapOccurrence,
  });

  final DateTime focusedMonth;
  final DateTime selectedDate;
  final Map<String, List<CalendarOccurrence>> occurrencesByDay;
  final Map<String, CalendarDayBackground> dayBackgrounds;
  final String? cellMediaDir;
  final ResolvedCalendarColors colors;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<DateTime> onLongPressDate;
  final ValueChanged<CalendarOccurrence> onTapOccurrence;

  @override
  Widget build(BuildContext context) {
    final days = CalendarDateUtils.monthGridDays(focusedMonth);
    final today = CalendarDateUtils.dateOnly(DateTime.now());
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // Cabecera de días de la semana (Lun .. Dom)
        Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: colors.gridLineColor, width: 1),
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              for (final label in CalendarDateUtils.weekdayShortLabels)
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colors.textColor.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        // Cuadrícula de 6 filas x 7 columnas
        Expanded(
          child: Column(
            children: [
              for (var week = 0; week < 6; week++)
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var col = 0; col < 7; col++)
                        _buildDayCell(
                          context: context,
                          day: days[week * 7 + col],
                          today: today,
                          colorScheme: colorScheme,
                          isDark: isDark,
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDayCell({
    required BuildContext context,
    required DateTime day,
    required DateTime today,
    required ColorScheme colorScheme,
    required bool isDark,
  }) {
    final dateKey = CalendarDateUtils.toDateKey(day);
    final isCurrentMonth = day.month == focusedMonth.month;
    final isToday = CalendarDateUtils.isSameDay(day, today);
    final isSelected = CalendarDateUtils.isSameDay(day, selectedDate);
    final items = occurrencesByDay[dateKey] ?? const [];
    final bg = dayBackgrounds[dateKey];
    final File? bgFile =
        bg != null ? resolveCellBackgroundFile(bg.mediaId, cellMediaDir) : null;

    final effectiveNumberColor = isToday
        ? colorScheme.onPrimary
        : isCurrentMonth
            ? colors.numberColor
            : colors.numberColor.withValues(alpha: 0.38);

    return Expanded(
      child: InkWell(
        onTap: () => onSelectDate(day),
        onLongPress: () => onLongPressDate(day),
        child: Container(
          decoration: BoxDecoration(
            color: isSelected
                ? colorScheme.primaryContainer.withValues(alpha: 0.28)
                : (!isCurrentMonth
                    ? colorScheme.surfaceContainerLowest.withValues(alpha: 0.35)
                    : Colors.transparent),
            border: Border(
              right: BorderSide(color: colors.gridLineColor, width: 0.8),
              bottom: BorderSide(color: colors.gridLineColor, width: 0.8),
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Capa 0: Imagen de fondo individual de la celda (si existe)
              if (bgFile != null) ...[
                Image.file(
                  bgFile,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
                ColoredBox(
                  color: (isDark ? Colors.black : Colors.white).withValues(
                    alpha: (bg?.overlayOpacity ?? 0.35).clamp(0.0, 0.85),
                  ),
                ),
              ],
              // Borde de selección sutil interior
              if (isSelected)
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: colorScheme.primary,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              // Capa 1: Número de celda + eventos/tareas intactos
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 3, 4, 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: isToday
                              ? BoxDecoration(
                                  color: colorScheme.primary,
                                  shape: BoxShape.circle,
                                )
                              : null,
                          child: Text(
                            '${day.day}',
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: effectiveNumberColor,
                                  fontWeight: isToday || isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                ),
                          ),
                        ),
                        if (bg != null)
                          Icon(
                            Icons.image_outlined,
                            size: 13,
                            color: colors.textColor.withValues(alpha: 0.65),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          const pillHeight = 19.0;
                          final maxPills = (box.maxHeight / pillHeight).floor();
                          if (maxPills <= 0 || items.isEmpty) {
                            return const SizedBox.shrink();
                          }

                          final hasOverflow = items.length > maxPills;
                          final visibleCount =
                              hasOverflow ? (maxPills - 1).clamp(0, items.length) : items.length;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < visibleCount; i++)
                                _MonthItemPill(
                                  occurrence: items[i],
                                  onTap: () => onTapOccurrence(items[i]),
                                ),
                              if (hasOverflow)
                                Padding(
                                  padding: const EdgeInsets.only(left: 2, top: 1),
                                  child: Text(
                                    '+${items.length - visibleCount} más',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: colors.textColor
                                              .withValues(alpha: 0.8),
                                        ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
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

class _MonthItemPill extends StatelessWidget {
  const _MonthItemPill({
    required this.occurrence,
    required this.onTap,
  });

  final CalendarOccurrence occurrence;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = occurrence.color;
    final fgColor =
        ThemeData.estimateBrightnessForColor(bgColor) == Brightness.dark
            ? Colors.white
            : Colors.black87;
    final timePrefix = occurrence.isAllDay
        ? ''
        : '${DateFormat.Hm().format(occurrence.start)} ';

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 17,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: occurrence.item.isCompleted
                ? bgColor.withValues(alpha: 0.45)
                : bgColor.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            children: [
              if (occurrence.isTask) ...[
                Icon(
                  occurrence.item.isCompleted
                      ? Icons.check_box
                      : Icons.check_box_outline_blank,
                  size: 11,
                  color: fgColor,
                ),
                const SizedBox(width: 2),
              ],
              Expanded(
                child: Text(
                  '$timePrefix${occurrence.item.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.15,
                    color: fgColor,
                    fontWeight: FontWeight.w500,
                    decoration: occurrence.item.isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
