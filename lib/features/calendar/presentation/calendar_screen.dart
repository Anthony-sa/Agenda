import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/notifications/notification_service.dart';
import '../domain/calendar_models.dart';
import '../domain/recurrence_engine.dart';
import 'calendar_providers.dart';
import 'widgets/calendar_item_form_dialog.dart';
import 'widgets/calendar_month_view.dart';
import 'widgets/calendar_style_dialog.dart';
import 'widgets/day_detail_panel.dart';
import 'widgets/time_grid_view.dart';
import 'widgets/weekly_schedule_dialog.dart';

class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewMode = ref.watch(calendarViewModeProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final itemsAsync = ref.watch(calendarItemsStreamProvider);
    final styleSetting = ref.watch(calendarStyleSettingsProvider).asData?.value;
    final dayBackgrounds =
        ref.watch(calendarDayBackgroundsProvider).asData?.value ?? const {};
    final cellMediaDir = ref.watch(cellMediaDirProvider).asData?.value;

    final colors = ResolvedCalendarColors.fromThemeAndSettings(
      Theme.of(context),
      styleSetting,
    );

    final items = itemsAsync.asData?.value ?? const <CalendarItem>[];

    // Rango visible según la vista activa (Mes / Semana / Día)
    final ({DateTime start, DateTime end, List<DateTime> days}) visibleRange =
        switch (viewMode) {
      CalendarViewMode.month => () {
          final gridDays = CalendarDateUtils.monthGridDays(selectedDate);
          return (start: gridDays.first, end: gridDays.last, days: gridDays);
        }(),
      CalendarViewMode.week => () {
          final weekDays = CalendarDateUtils.daysOfWeek(selectedDate);
          return (start: weekDays.first, end: weekDays.last, days: weekDays);
        }(),
      CalendarViewMode.day => (
          start: selectedDate,
          end: selectedDate,
          days: [selectedDate],
        ),
    };

    final occurrences = CalendarRecurrenceEngine.expandItems(
      items,
      rangeStart: visibleRange.start,
      rangeEnd: visibleRange.end,
    );
    final occurrencesByDay = CalendarRecurrenceEngine.groupByDateKey(
      occurrences,
      visibleRange.days,
    );

    final selectedKey = CalendarDateUtils.toDateKey(selectedDate);
    final selectedDayOccurrences = occurrencesByDay[selectedKey] ?? const [];

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showItemFormDialog(
          context: context,
          ref: ref,
          initialDate: selectedDate,
        ),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo'),
      ),
      body: Column(
        children: [
          _CalendarToolbar(
            viewMode: viewMode,
            selectedDate: selectedDate,
            colors: colors,
            onPrevious: () =>
                ref.read(selectedDateProvider.notifier).previousPeriod(viewMode),
            onNext: () =>
                ref.read(selectedDateProvider.notifier).nextPeriod(viewMode),
            onToday: () => ref.read(selectedDateProvider.notifier).goToToday(),
            onModeChanged: (mode) =>
                ref.read(calendarViewModeProvider.notifier).setMode(mode),
            onOpenStyleDialog: () => _openStyleDialog(context, ref, styleSetting),
            onOpenWeeklySchedule: () => showDialog<void>(
              context: context,
              builder: (_) => const WeeklyScheduleDialog(),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final showSidePanel =
                    viewMode == CalendarViewMode.month && constraints.maxWidth >= 900;

                return Row(
                  children: [
                    Expanded(
                      child: switch (viewMode) {
                        CalendarViewMode.month => CalendarMonthView(
                            focusedMonth: selectedDate,
                            selectedDate: selectedDate,
                            occurrencesByDay: occurrencesByDay,
                            dayBackgrounds: dayBackgrounds,
                            cellMediaDir: cellMediaDir,
                            colors: colors,
                            onSelectDate: (day) {
                              ref
                                  .read(selectedDateProvider.notifier)
                                  .selectDate(day);
                              if (!showSidePanel) {
                                _showMobileDaySheet(
                                  context: context,
                                  ref: ref,
                                  day: day,
                                  dayOccurrences: occurrencesByDay[
                                          CalendarDateUtils.toDateKey(day)] ??
                                      const [],
                                  dayBackground: dayBackgrounds[
                                      CalendarDateUtils.toDateKey(day)],
                                );
                              }
                            },
                            onLongPressDate: (day) {
                              ref
                                  .read(selectedDateProvider.notifier)
                                  .selectDate(day);
                              _showCellBackgroundDialog(
                                context: context,
                                ref: ref,
                                date: day,
                                currentBg: dayBackgrounds[
                                    CalendarDateUtils.toDateKey(day)],
                              );
                            },
                            onTapOccurrence: (occ) =>
                                _showOccurrenceInfoDialog(context, ref, occ),
                          ),
                        CalendarViewMode.week => _buildTimeView(
                            context: context,
                            ref: ref,
                            visibleDays: visibleRange.days,
                            selectedDate: selectedDate,
                            occurrences: occurrences,
                            colors: colors,
                          ),
                        CalendarViewMode.day => _buildTimeView(
                            context: context,
                            ref: ref,
                            visibleDays: visibleRange.days,
                            selectedDate: selectedDate,
                            occurrences: occurrences,
                            colors: colors,
                          ),
                      },
                    ),
                    if (showSidePanel)
                      SizedBox(
                        width: 310,
                        child: DayDetailPanel(
                          selectedDate: selectedDate,
                          occurrences: selectedDayOccurrences,
                          dayBackground: dayBackgrounds[selectedKey],
                          onAddItem: () => _showItemFormDialog(
                            context: context,
                            ref: ref,
                            initialDate: selectedDate,
                          ),
                          onTapItem: (occ) =>
                              _showOccurrenceInfoDialog(context, ref, occ),
                          onToggleTask: (occ, completed) async {
                            await ref
                                .read(databaseProvider)
                                .toggleTaskCompleted(occ.item.id, completed);
                            await _rescheduleNotifications(ref);
                          },
                          onDeleteItem: (occ) async {
                            await ref
                                .read(databaseProvider)
                                .softDeleteCalendarItem(occ.item.id);
                            await _rescheduleNotifications(ref);
                          },
                          onConfigureCellBackground: () =>
                              _showCellBackgroundDialog(
                            context: context,
                            ref: ref,
                            date: selectedDate,
                            currentBg: dayBackgrounds[selectedKey],
                          ),
                          onRemoveCellBackground: () => ref
                              .read(databaseProvider)
                              .softDeleteCalendarDayBackground(selectedKey),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeView({
    required BuildContext context,
    required WidgetRef ref,
    required List<DateTime> visibleDays,
    required DateTime selectedDate,
    required List<CalendarOccurrence> occurrences,
    required ResolvedCalendarColors colors,
  }) {
    final today = CalendarDateUtils.dateOnly(DateTime.now());
    final blocks = buildTimeGridBlocksFromOccurrences(
      visibleDays: visibleDays,
      occurrences: occurrences,
      onTapOccurrence: (occ) => _showOccurrenceInfoDialog(context, ref, occ),
      onToggleTask: (occ, completed) async {
        await ref
            .read(databaseProvider)
            .toggleTaskCompleted(occ.item.id, completed);
        await _rescheduleNotifications(ref);
      },
    );

    return TimeGridView(
      columns: [
        for (final day in visibleDays)
          TimeGridColumnHeader(
            weekdayLabel:
                CalendarDateUtils.weekdayShortLabels[day.weekday - 1],
            dayNumber: day.day,
            isToday: CalendarDateUtils.isSameDay(day, today),
            isSelected: CalendarDateUtils.isSameDay(day, selectedDate),
            onTap: () => ref.read(selectedDateProvider.notifier).selectDate(day),
          ),
      ],
      allDayBlocks: blocks.allDay,
      timedBlocks: blocks.timed,
      colors: colors,
      onEmptySlotTap: (dayIndex, hour) {
        final targetDay = visibleDays[dayIndex];
        _showItemFormDialog(
          context: context,
          ref: ref,
          initialDate: targetDay,
          initialHour: hour,
        );
      },
    );
  }

  Future<void> _openStyleDialog(
    BuildContext context,
    WidgetRef ref,
    CalendarStyleSetting? current,
  ) {
    final db = ref.read(databaseProvider);
    return showDialog<void>(
      context: context,
      builder: (_) => CalendarStyleDialog(
        initialSettings: current,
        onSave: ({textColor, numberColor, gridLineColor}) =>
            db.upsertCalendarStyleSettings(
          textColor: textColor,
          numberColor: numberColor,
          gridLineColor: gridLineColor,
        ),
        onReset: db.resetCalendarStyleSettings,
      ),
    );
  }

  Future<void> _showMobileDaySheet({
    required BuildContext context,
    required WidgetRef ref,
    required DateTime day,
    required List<CalendarOccurrence> dayOccurrences,
    required CalendarDayBackground? dayBackground,
  }) {
    final dateKey = CalendarDateUtils.toDateKey(day);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SizedBox(
        height: 380,
        child: DayDetailPanel(
          selectedDate: day,
          occurrences: dayOccurrences,
          dayBackground: dayBackground,
          onAddItem: () {
            Navigator.of(sheetContext).pop();
            _showItemFormDialog(
              context: context,
              ref: ref,
              initialDate: day,
            );
          },
          onTapItem: (occ) {
            Navigator.of(sheetContext).pop();
            _showOccurrenceInfoDialog(context, ref, occ);
          },
          onToggleTask: (occ, completed) async {
            await ref
                .read(databaseProvider)
                .toggleTaskCompleted(occ.item.id, completed);
            await _rescheduleNotifications(ref);
            if (sheetContext.mounted) Navigator.of(sheetContext).pop();
          },
          onDeleteItem: (occ) async {
            await ref
                .read(databaseProvider)
                .softDeleteCalendarItem(occ.item.id);
            await _rescheduleNotifications(ref);
            if (sheetContext.mounted) Navigator.of(sheetContext).pop();
          },
          onConfigureCellBackground: () {
            Navigator.of(sheetContext).pop();
            _showCellBackgroundDialog(
              context: context,
              ref: ref,
              date: day,
              currentBg: dayBackground,
            );
          },
          onRemoveCellBackground: () {
            ref
                .read(databaseProvider)
                .softDeleteCalendarDayBackground(dateKey);
            Navigator.of(sheetContext).pop();
          },
        ),
      ),
    );
  }

  Future<void> _showCellBackgroundDialog({
    required BuildContext context,
    required WidgetRef ref,
    required DateTime date,
    required CalendarDayBackground? currentBg,
  }) {
    final dateKey = CalendarDateUtils.toDateKey(date);
    final pathController = TextEditingController(text: currentBg?.mediaId ?? '');
    var opacity = currentBg?.overlayOpacity ?? 0.35;

    return showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('Fondo de celda ($dateKey)'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'En el Día 6 conectaremos el selector visual de galería y cámara. '
                  'Mientras tanto puedes probar ya la capa de fondo indicando la ruta '
                  'de una imagen local o ajustar la opacidad del velo.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pathController,
                  decoration: const InputDecoration(
                    labelText: 'Ruta de imagen local',
                    hintText: r'Ej: C:\Users\...\foto.jpg',
                  ),
                ),
                const SizedBox(height: 12),
                Text('Opacidad del velo de contraste: ${(opacity * 100).round()}%'),
                Slider(
                  value: opacity,
                  min: 0.0,
                  max: 0.85,
                  onChanged: (v) => setState(() => opacity = v),
                ),
              ],
            ),
          ),
          actions: [
            if (currentBg != null)
              TextButton(
                onPressed: () async {
                  await ref
                      .read(databaseProvider)
                      .softDeleteCalendarDayBackground(dateKey);
                  if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                },
                child: const Text('Quitar fondo'),
              ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                final path = pathController.text.trim();
                if (path.isNotEmpty) {
                  await ref.read(databaseProvider).upsertCalendarDayBackground(
                        dateKey: dateKey,
                        mediaId: path,
                        overlayOpacity: opacity,
                      );
                }
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showOccurrenceInfoDialog(
    BuildContext context,
    WidgetRef ref,
    CalendarOccurrence occ,
  ) {
    final timeRange = occ.isAllDay
        ? 'Todo el día'
        : '${DateFormat('dd/MM/yyyy HH:mm').format(occ.start)} – ${DateFormat.Hm().format(occ.end)}';

    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            Icon(
              occ.isTask ? Icons.task_alt : Icons.event,
              color: occ.color,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(occ.item.title)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(timeRange),
            if (occ.item.location != null &&
                occ.item.location!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.place_outlined, size: 16),
                  const SizedBox(width: 4),
                  Expanded(child: Text(occ.item.location!)),
                ],
              ),
            ],
            if (occ.item.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(occ.item.description),
            ],
            if (occ.item.recurrenceType != 'none') ...[
              const SizedBox(height: 8),
              Text(
                'Repetición: ${_formatRecurrenceLabel(occ.item)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (occ.item.reminderMinutes != null) ...[
              const SizedBox(height: 4),
              Text(
                'Recordatorio: ${_formatReminderLabel(occ.item.reminderMinutes!)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
        actions: [
          if (occ.isTask)
            TextButton(
              onPressed: () async {
                await ref
                    .read(databaseProvider)
                    .toggleTaskCompleted(occ.item.id, !occ.item.isCompleted);
                await _rescheduleNotifications(ref);
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              },
              child: Text(
                occ.item.isCompleted
                    ? 'Marcar pendiente'
                    : 'Marcar completada',
              ),
            ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _showItemFormDialog(
                context: context,
                ref: ref,
                initialDate: occ.start,
                existingItem: occ.item,
              );
            },
            child: const Text('Editar'),
          ),
          TextButton(
            onPressed: () async {
              await ref
                  .read(databaseProvider)
                  .softDeleteCalendarItem(occ.item.id);
              await _rescheduleNotifications(ref);
              if (dialogContext.mounted) Navigator.of(dialogContext).pop();
            },
            child: const Text('Eliminar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  String _formatRecurrenceLabel(CalendarItem item) {
    final n = item.recurrenceInterval;
    return switch (item.recurrenceType) {
      'daily' => n == 1 ? 'Diaria' : 'Cada $n días',
      'weekly' => n == 1 ? 'Semanal' : 'Cada $n semanas',
      'monthly' => n == 1 ? 'Mensual' : 'Cada $n meses',
      _ => 'Sin repetición',
    };
  }

  String _formatReminderLabel(int minutes) => switch (minutes) {
        0 => 'A la hora exacta',
        10 => '10 minutos antes',
        30 => '30 minutos antes',
        60 => '1 hora antes',
        1440 => '1 día antes',
        _ => '$minutes minutos antes',
      };

  Future<void> _rescheduleNotifications(WidgetRef ref) async {
    final db = ref.read(databaseProvider);
    final items = await db.getActiveCalendarItems();
    await ref.read(notificationServiceProvider).rescheduleAll(items);
  }

  Future<void> _showItemFormDialog({
    required BuildContext context,
    required WidgetRef ref,
    required DateTime initialDate,
    int initialHour = 9,
    int initialMinute = 0,
    CalendarItem? existingItem,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => CalendarItemFormDialog(
        initialDate: initialDate,
        initialHour: initialHour,
        initialMinute: initialMinute,
        existingItem: existingItem,
        onSave: (companion) async {
          await ref.read(databaseProvider).upsertCalendarItem(companion);
          await _rescheduleNotifications(ref);
        },
      ),
    );
  }
}

class _CalendarToolbar extends StatelessWidget {
  const _CalendarToolbar({
    required this.viewMode,
    required this.selectedDate,
    required this.colors,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
    required this.onModeChanged,
    required this.onOpenStyleDialog,
    required this.onOpenWeeklySchedule,
  });

  final CalendarViewMode viewMode;
  final DateTime selectedDate;
  final ResolvedCalendarColors colors;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;
  final ValueChanged<CalendarViewMode> onModeChanged;
  final VoidCallback onOpenStyleDialog;
  final VoidCallback onOpenWeeklySchedule;

  String _formatPeriodTitle() {
    switch (viewMode) {
      case CalendarViewMode.month:
        final raw = DateFormat('MMMM yyyy', 'es_ES').format(selectedDate);
        return raw[0].toUpperCase() + raw.substring(1);
      case CalendarViewMode.week:
        final days = CalendarDateUtils.daysOfWeek(selectedDate);
        final first = days.first;
        final last = days.last;
        final fmtShort = DateFormat('d MMM', 'es_ES');
        return '${fmtShort.format(first)} – ${fmtShort.format(last)} ${last.year}';
      case CalendarViewMode.day:
        final raw = DateFormat('EEEE, d MMM yyyy', 'es_ES').format(selectedDate);
        return raw[0].toUpperCase() + raw.substring(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titleText = Text(
      _formatPeriodTitle(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: colors.textColor,
            fontWeight: FontWeight.bold,
          ),
    );

    final navControls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            visualDensity: VisualDensity.compact,
          ),
          onPressed: onToday,
          child: const Text('Hoy'),
        ),
        IconButton(
          tooltip: 'Anterior',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.chevron_left),
          onPressed: onPrevious,
        ),
        IconButton(
          tooltip: 'Siguiente',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.chevron_right),
          onPressed: onNext,
        ),
      ],
    );

    final modeAndActions = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<CalendarViewMode>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          segments: [
            for (final m in CalendarViewMode.values)
              ButtonSegment(value: m, label: Text(m.label)),
          ],
          selected: {viewMode},
          onSelectionChanged: (s) => onModeChanged(s.first),
        ),
        IconButton.outlined(
          tooltip: 'Horario semanal estándar',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.view_week_outlined, size: 20),
          onPressed: onOpenWeeklySchedule,
        ),
        IconButton.outlined(
          tooltip: 'Colores del calendario',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.palette_outlined, size: 20),
          onPressed: onOpenStyleDialog,
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 720) {
            return Row(
              children: [
                navControls,
                const SizedBox(width: 6),
                Expanded(child: titleText),
                const SizedBox(width: 8),
                modeAndActions,
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  navControls,
                  const SizedBox(width: 4),
                  Expanded(child: titleText),
                ],
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: modeAndActions,
              ),
            ],
          );
        },
      ),
    );
  }
}
