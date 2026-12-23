import 'package:material_ui/material_ui.dart';

import '../../domain/calendar_models.dart';
import '../../domain/recurrence_engine.dart';

/// Cabecera de columna para [TimeGridView].
class TimeGridColumnHeader {
  const TimeGridColumnHeader({
    required this.weekdayLabel,
    this.dayNumber,
    this.isToday = false,
    this.isSelected = false,
    this.onTap,
  });

  final String weekdayLabel;
  final int? dayNumber;
  final bool isToday;
  final bool isSelected;
  final VoidCallback? onTap;
}

/// Cuadrícula horaria de 24h reutilizable para:
/// 1) Vista Semanal (7 columnas)
/// 2) Vista Diaria (1 columna)
/// 3) Horario Semanal Estándar en ventana emergente (Día 3)
class TimeGridView extends StatefulWidget {
  const TimeGridView({
    super.key,
    required this.columns,
    required this.timedBlocks,
    required this.colors,
    this.allDayBlocks = const [],
    this.showCurrentTimeIndicator = true,
    this.hourHeight = 60.0,
    this.initialScrollHour = 7.5,
    this.onEmptySlotTap,
  });

  final List<TimeGridColumnHeader> columns;
  final List<TimeGridBlock> timedBlocks;
  final List<TimeGridBlock> allDayBlocks;
  final ResolvedCalendarColors colors;
  final bool showCurrentTimeIndicator;
  final double hourHeight;
  final double initialScrollHour;
  final void Function(int dayIndex, int hour)? onEmptySlotTap;

  @override
  State<TimeGridView> createState() => _TimeGridViewState();
}

class _TimeGridViewState extends State<TimeGridView> {
  static const double _timeAxisWidth = 56.0;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController(
      initialScrollOffset:
          (widget.initialScrollHour * widget.hourHeight).clamp(0.0, 1200.0),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final totalHeight = 24 * widget.hourHeight;
    final now = DateTime.now();
    final nowMinutes = now.hour * 60 + now.minute;

    return Column(
      children: [
        // Cabecera de columnas (días)
        Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: widget.colors.gridLineColor),
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              const SizedBox(width: _timeAxisWidth),
              for (final col in widget.columns)
                Expanded(
                  child: InkWell(
                    onTap: col.onTap,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            col.weekdayLabel,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: col.isToday
                                      ? colorScheme.primary
                                      : widget.colors.textColor
                                          .withValues(alpha: 0.8),
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          if (col.dayNumber != null) ...[
                            const SizedBox(height: 4),
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: col.isToday
                                  ? BoxDecoration(
                                      color: colorScheme.primary,
                                      shape: BoxShape.circle,
                                    )
                                  : col.isSelected
                                      ? BoxDecoration(
                                          color: colorScheme.primaryContainer,
                                          shape: BoxShape.circle,
                                        )
                                      : null,
                              child: Text(
                                '${col.dayNumber}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(
                                      color: col.isToday
                                          ? colorScheme.onPrimary
                                          : widget.colors.numberColor,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Franja superior de "Todo el día" / tareas sin hora fija
        if (widget.allDayBlocks.isNotEmpty)
          Container(
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow.withValues(alpha: 0.6),
              border: Border(
                bottom: BorderSide(color: widget.colors.gridLineColor),
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _timeAxisWidth,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4, right: 6),
                    child: Text(
                      'Todo el\ndía',
                      textAlign: TextAlign.right,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color:
                                widget.colors.textColor.withValues(alpha: 0.7),
                          ),
                    ),
                  ),
                ),
                for (var colIndex = 0;
                    colIndex < widget.columns.length;
                    colIndex++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final block in widget.allDayBlocks
                              .where((b) => b.dayIndex == colIndex))
                            _AllDayChip(block: block),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

        // Cuerpo con scroll de 24 horas
        Expanded(
          child: SingleChildScrollView(
            controller: _scrollController,
            child: SizedBox(
              height: totalHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Eje izquierdo de horas (00:00 .. 23:00)
                  SizedBox(
                    width: _timeAxisWidth,
                    child: Stack(
                      children: [
                        for (var h = 0; h < 24; h++)
                          Positioned(
                            top: h * widget.hourHeight - 7,
                            right: 8,
                            child: h == 0
                                ? const SizedBox.shrink()
                                : Text(
                                    '${h.toString().padLeft(2, '0')}:00',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: widget.colors.textColor
                                              .withValues(alpha: 0.72),
                                        ),
                                  ),
                          ),
                      ],
                    ),
                  ),

                  // Columnas horarias
                  for (var colIndex = 0;
                      colIndex < widget.columns.length;
                      colIndex++)
                    Expanded(
                      child: _buildDayColumn(
                        context: context,
                        colIndex: colIndex,
                        column: widget.columns[colIndex],
                        totalHeight: totalHeight,
                        nowMinutes: nowMinutes,
                        colorScheme: colorScheme,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDayColumn({
    required BuildContext context,
    required int colIndex,
    required TimeGridColumnHeader column,
    required double totalHeight,
    required int nowMinutes,
    required ColorScheme colorScheme,
  }) {
    final dayBlocks =
        widget.timedBlocks.where((b) => b.dayIndex == colIndex).toList();
    final positioned = _layoutOverlappingBlocks(dayBlocks);

    return Container(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: widget.colors.gridLineColor, width: 0.8),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final colWidth = constraints.maxWidth;

          return Stack(
            children: [
              // Líneas de cada hora + área pulsable para crear rápido
              Column(
                children: [
                  for (var h = 0; h < 24; h++)
                    InkWell(
                      onTap: widget.onEmptySlotTap != null
                          ? () => widget.onEmptySlotTap!(colIndex, h)
                          : null,
                      child: Container(
                        height: widget.hourHeight,
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: widget.colors.gridLineColor
                                  .withValues(alpha: h == 0 ? 0.0 : 0.75),
                              width: 0.7,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              // Bloques de eventos/tareas con cálculo de carriles solapados
              for (final p in positioned)
                _buildPositionedBlock(
                  context: context,
                  layout: p,
                  colWidth: colWidth,
                ),

              // Línea roja/primaria de hora actual
              if (widget.showCurrentTimeIndicator && column.isToday)
                Positioned(
                  top: (nowMinutes / 60.0) * widget.hourHeight,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: colorScheme.error,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Container(
                            height: 2,
                            color: colorScheme.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPositionedBlock({
    required BuildContext context,
    required _BlockLayout layout,
    required double colWidth,
  }) {
    final block = layout.block;
    final startMin = block.startMinute.clamp(0, 1435);
    final endMin = block.endMinute.clamp(startMin + 15, 1440);
    final top = (startMin / 60.0) * widget.hourHeight;
    final height = ((endMin - startMin) / 60.0) * widget.hourHeight;
    final laneWidth = colWidth / layout.laneCount;
    final left = layout.laneIndex * laneWidth + 1.5;
    final width = (laneWidth - 3.0).clamp(18.0, colWidth);

    final fgColor =
        ThemeData.estimateBrightnessForColor(block.color) == Brightness.dark
            ? Colors.white
            : Colors.black87;

    return Positioned(
      top: top,
      left: left,
      width: width,
      height: height.clamp(22.0, 24 * widget.hourHeight),
      child: Material(
        color: block.isCompleted
            ? block.color.withValues(alpha: 0.48)
            : block.color.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: block.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (block.isTask)
                      GestureDetector(
                        onTap: block.onToggleCompleted != null
                            ? () => block.onToggleCompleted!(!block.isCompleted)
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(
                            block.isCompleted
                                ? Icons.check_box
                                : Icons.check_box_outline_blank,
                            size: 14,
                            color: fgColor,
                          ),
                        ),
                      ),
                    Expanded(
                      child: Text(
                        block.title,
                        maxLines: height > 44 ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: fgColor,
                          decoration: block.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
                if (block.subtitle != null &&
                    block.subtitle!.isNotEmpty &&
                    height >= 38)
                  Text(
                    block.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: fgColor.withValues(alpha: 0.85),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Calcula carriles sin solapamiento para bloques coincidentes en la misma columna.
  List<_BlockLayout> _layoutOverlappingBlocks(List<TimeGridBlock> blocks) {
    if (blocks.isEmpty) return const [];
    final sorted = [...blocks]
      ..sort((a, b) => a.startMinute.compareTo(b.startMinute));

    final result = <_BlockLayout>[];
    var cluster = <TimeGridBlock>[];
    var clusterEnd = -1;

    void flushCluster() {
      if (cluster.isEmpty) return;
      final laneEnds = <int>[];
      final assignments = <int>[];

      for (final b in cluster) {
        var assignedLane = -1;
        for (var i = 0; i < laneEnds.length; i++) {
          if (laneEnds[i] <= b.startMinute) {
            assignedLane = i;
            laneEnds[i] = b.endMinute;
            break;
          }
        }
        if (assignedLane == -1) {
          assignedLane = laneEnds.length;
          laneEnds.add(b.endMinute);
        }
        assignments.add(assignedLane);
      }

      final laneCount = laneEnds.length;
      for (var i = 0; i < cluster.length; i++) {
        result.add(
          _BlockLayout(
            block: cluster[i],
            laneIndex: assignments[i],
            laneCount: laneCount,
          ),
        );
      }
      cluster = [];
      clusterEnd = -1;
    }

    for (final b in sorted) {
      if (cluster.isEmpty || b.startMinute < clusterEnd) {
        cluster.add(b);
        if (b.endMinute > clusterEnd) clusterEnd = b.endMinute;
      } else {
        flushCluster();
        cluster.add(b);
        clusterEnd = b.endMinute;
      }
    }
    flushCluster();
    return result;
  }
}

class _BlockLayout {
  const _BlockLayout({
    required this.block,
    required this.laneIndex,
    required this.laneCount,
  });

  final TimeGridBlock block;
  final int laneIndex;
  final int laneCount;
}

class _AllDayChip extends StatelessWidget {
  const _AllDayChip({required this.block});

  final TimeGridBlock block;

  @override
  Widget build(BuildContext context) {
    final fgColor =
        ThemeData.estimateBrightnessForColor(block.color) == Brightness.dark
            ? Colors.white
            : Colors.black87;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: block.isCompleted
            ? block.color.withValues(alpha: 0.45)
            : block.color.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(5),
        child: InkWell(
          onTap: block.onTap,
          borderRadius: BorderRadius.circular(5),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            child: Row(
              children: [
                if (block.isTask)
                  GestureDetector(
                    onTap: block.onToggleCompleted != null
                        ? () => block.onToggleCompleted!(!block.isCompleted)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(
                        block.isCompleted
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        size: 13,
                        color: fgColor,
                      ),
                    ),
                  ),
                Expanded(
                  child: Text(
                    block.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: fgColor,
                      decoration: block.isCompleted
                          ? TextDecoration.lineThrough
                          : null,
                    ),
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

/// Convierte una lista de [CalendarOccurrence] y los días visibles en bloques
/// `allDay` y `timed` listos para [TimeGridView].
({List<TimeGridBlock> allDay, List<TimeGridBlock> timed})
    buildTimeGridBlocksFromOccurrences({
  required List<DateTime> visibleDays,
  required List<CalendarOccurrence> occurrences,
  required ValueChanged<CalendarOccurrence> onTapOccurrence,
  required void Function(CalendarOccurrence occurrence, bool completed)
      onToggleTask,
}) {
  final allDay = <TimeGridBlock>[];
  final timed = <TimeGridBlock>[];

  for (var colIdx = 0; colIdx < visibleDays.length; colIdx++) {
    final day = CalendarDateUtils.dateOnly(visibleDays[colIdx]);
    final dayEnd = DateTime(day.year, day.month, day.day, 23, 59, 59, 999);

    for (final occ in occurrences) {
      if (occ.end.isBefore(day) || occ.start.isAfter(dayEnd)) continue;

      if (occ.isAllDay) {
        allDay.add(
          TimeGridBlock(
            id: '${occ.item.id}_$colIdx',
            dayIndex: colIdx,
            startMinute: 0,
            endMinute: 1440,
            title: occ.item.title,
            color: occ.color,
            isTask: occ.isTask,
            isCompleted: occ.item.isCompleted,
            onTap: () => onTapOccurrence(occ),
            onToggleCompleted: (v) => onToggleTask(occ, v),
          ),
        );
      } else {
        final effectiveStart = occ.start.isBefore(day) ? day : occ.start;
        final effectiveEnd = occ.end.isAfter(dayEnd)
            ? DateTime(day.year, day.month, day.day, 23, 59)
            : occ.end;

        final startMin = effectiveStart.hour * 60 + effectiveStart.minute;
        var endMin = effectiveEnd.hour * 60 + effectiveEnd.minute;
        if (endMin <= startMin) endMin = (startMin + 30).clamp(15, 1440);

        final startText =
            '${effectiveStart.hour.toString().padLeft(2, '0')}:${effectiveStart.minute.toString().padLeft(2, '0')}';
        final endText =
            '${effectiveEnd.hour.toString().padLeft(2, '0')}:${effectiveEnd.minute.toString().padLeft(2, '0')}';

        timed.add(
          TimeGridBlock(
            id: '${occ.item.id}_${occ.start.millisecondsSinceEpoch}_$colIdx',
            dayIndex: colIdx,
            startMinute: startMin,
            endMinute: endMin,
            title: occ.item.title,
            subtitle: '$startText – $endText',
            color: occ.color,
            isTask: occ.isTask,
            isCompleted: occ.item.isCompleted,
            onTap: () => onTapOccurrence(occ),
            onToggleCompleted: (v) => onToggleTask(occ, v),
          ),
        );
      }
    }
  }

  return (allDay: allDay, timed: timed);
}
