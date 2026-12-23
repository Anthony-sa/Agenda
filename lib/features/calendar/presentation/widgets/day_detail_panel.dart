import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/calendar_models.dart';

class DayDetailPanel extends StatelessWidget {
  const DayDetailPanel({
    super.key,
    required this.selectedDate,
    required this.occurrences,
    required this.dayBackground,
    required this.onAddItem,
    required this.onTapItem,
    required this.onToggleTask,
    required this.onDeleteItem,
    required this.onConfigureCellBackground,
    required this.onRemoveCellBackground,
  });

  final DateTime selectedDate;
  final List<CalendarOccurrence> occurrences;
  final CalendarDayBackground? dayBackground;
  final VoidCallback onAddItem;
  final ValueChanged<CalendarOccurrence> onTapItem;
  final void Function(CalendarOccurrence occurrence, bool completed)
      onToggleTask;
  final ValueChanged<CalendarOccurrence> onDeleteItem;
  final VoidCallback onConfigureCellBackground;
  final VoidCallback onRemoveCellBackground;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rawDate = DateFormat('EEEE, d \'de\' MMMM', 'es_ES').format(selectedDate);
    final formattedDate =
        rawDate.isEmpty ? rawDate : rawDate[0].toUpperCase() + rawDate.substring(1);

    return Card(
      margin: const EdgeInsets.fromLTRB(8, 8, 12, 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    formattedDate,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                IconButton(
                  tooltip: 'Añadir evento o tarea',
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: onAddItem,
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Acceso rápido a imagen de fondo de esta celda (vista mensual)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.image_outlined, size: 16),
                  label: Text(
                    dayBackground != null
                        ? 'Cambiar foto de celda'
                        : 'Foto de celda',
                  ),
                  onPressed: onConfigureCellBackground,
                ),
                if (dayBackground != null)
                  ActionChip(
                    avatar: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('Quitar foto'),
                    onPressed: onRemoveCellBackground,
                  ),
              ],
            ),
            const Divider(height: 20),
            Expanded(
              child: occurrences.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.event_available_outlined,
                            size: 40,
                            color: cs.onSurfaceVariant.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Sin eventos ni tareas este día',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: cs.onSurfaceVariant),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: occurrences.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final occ = occurrences[index];
                        final timeLabel = occ.isAllDay
                            ? 'Todo el día'
                            : '${DateFormat.Hm().format(occ.start)} – ${DateFormat.Hm().format(occ.end)}';

                        return Container(
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest
                                .withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(12),
                            border: Border(
                              left: BorderSide(color: occ.color, width: 4),
                            ),
                          ),
                          child: ListTile(
                            dense: true,
                            onTap: () => onTapItem(occ),
                            contentPadding:
                                const EdgeInsets.only(left: 10, right: 4),
                            leading: occ.isTask
                                ? Checkbox(
                                    value: occ.item.isCompleted,
                                    onChanged: (v) =>
                                        onToggleTask(occ, v ?? false),
                                  )
                                : Icon(Icons.event, color: occ.color, size: 20),
                            title: Text(
                              occ.item.title,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                decoration: occ.item.isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Text(timeLabel),
                                    if (occ.item.recurrenceType != 'none') ...[
                                      const SizedBox(width: 6),
                                      Icon(
                                        Icons.repeat,
                                        size: 13,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ],
                                  ],
                                ),
                                if (occ.item.description.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      occ.item.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: cs.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                              ],
                            ),
                            trailing: IconButton(
                              tooltip: 'Eliminar',
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () => onDeleteItem(occ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
