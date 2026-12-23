import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../domain/calendar_models.dart';
import '../../domain/recurrence_engine.dart';
import '../calendar_providers.dart';
import 'time_grid_view.dart';

/// Ventana emergente independiente del Horario Semanal Estándar.
/// Reutiliza [TimeGridView] (Lunes–Domingo) y se guarda en `weekly_schedule_blocks`,
/// sin mezclarse ni aparecer en el calendario real.
class WeeklyScheduleDialog extends ConsumerWidget {
  const WeeklyScheduleDialog({super.key});

  static const List<String> _weekdayFullNames = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocks =
        ref.watch(weeklyScheduleBlocksProvider).asData?.value ?? const [];
    final styleSetting = ref.watch(calendarStyleSettingsProvider).asData?.value;
    final colors = ResolvedCalendarColors.fromThemeAndSettings(
      Theme.of(context),
      styleSetting,
    );

    final timedBlocks = [
      for (final b in blocks)
        TimeGridBlock(
          id: b.id,
          dayIndex: (b.dayOfWeek - 1).clamp(0, 6),
          startMinute: b.startMinute,
          endMinute: b.endMinute,
          title: b.title,
          subtitle: _buildBlockSubtitle(b),
          color: Color(b.color),
          onTap: () => _openBlockForm(
            context: context,
            ref: ref,
            existing: b,
          ),
        ),
    ];

    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 760;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isWide ? 36 : 10,
        vertical: isWide ? 28 : 16,
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 1120,
          maxHeight: isWide ? 760 : size.height * 0.9,
        ),
        child: Column(
          children: [
            // Cabecera de la ventana emergente
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                border: Border(
                  bottom: BorderSide(color: colors.gridLineColor),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.view_week_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Horario semanal estándar',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        Text(
                          'Plantilla de consulta independiente (no modifica tu calendario). Pulsa una hora o "+ Bloque" para editar.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => _openBlockForm(
                      context: context,
                      ref: ref,
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Bloque'),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Cuadrícula semanal reutilizada (Lunes..Domingo)
            Expanded(
              child: TimeGridView(
                columns: [
                  for (final label in CalendarDateUtils.weekdayShortLabels)
                    TimeGridColumnHeader(weekdayLabel: label),
                ],
                timedBlocks: timedBlocks,
                colors: colors,
                showCurrentTimeIndicator: false,
                initialScrollHour: 7.5,
                onEmptySlotTap: (dayIndex, hour) => _openBlockForm(
                  context: context,
                  ref: ref,
                  initialDayOfWeek: dayIndex + 1,
                  initialHour: hour,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _buildBlockSubtitle(WeeklyScheduleBlock b) {
    final start =
        '${(b.startMinute ~/ 60).toString().padLeft(2, '0')}:${(b.startMinute % 60).toString().padLeft(2, '0')}';
    final end =
        '${(b.endMinute ~/ 60).toString().padLeft(2, '0')}:${(b.endMinute % 60).toString().padLeft(2, '0')}';
    if (b.notes.isEmpty) return '$start – $end';
    return '$start – $end · ${b.notes}';
  }

  Future<void> _openBlockForm({
    required BuildContext context,
    required WidgetRef ref,
    int initialDayOfWeek = 1,
    int initialHour = 9,
    WeeklyScheduleBlock? existing,
  }) {
    final db = ref.read(databaseProvider);
    return showDialog<void>(
      context: context,
      builder: (_) => WeeklyBlockFormDialog(
        weekdayNames: _weekdayFullNames,
        initialDayOfWeek: initialDayOfWeek,
        initialHour: initialHour,
        existing: existing,
        onSave: db.upsertWeeklyBlock,
        onDelete: existing != null
            ? () => db.softDeleteWeeklyBlock(existing.id)
            : null,
      ),
    );
  }
}

class WeeklyBlockFormDialog extends StatefulWidget {
  const WeeklyBlockFormDialog({
    super.key,
    required this.weekdayNames,
    this.initialDayOfWeek = 1,
    this.initialHour = 9,
    this.existing,
    required this.onSave,
    this.onDelete,
  });

  final List<String> weekdayNames;
  final int initialDayOfWeek;
  final int initialHour;
  final WeeklyScheduleBlock? existing;
  final Future<void> Function(WeeklyScheduleBlocksCompanion companion) onSave;
  final Future<void> Function()? onDelete;

  @override
  State<WeeklyBlockFormDialog> createState() => _WeeklyBlockFormDialogState();
}

class _WeeklyBlockFormDialogState extends State<WeeklyBlockFormDialog> {
  static const List<int> _blockColors = [
    0xFF4F46E5,
    0xFF2563EB,
    0xFF0D9488,
    0xFF16A34A,
    0xFFCA8A04,
    0xFFEA580C,
    0xFFDC2626,
    0xFF9333EA,
  ];

  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late int _dayOfWeek;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late int _selectedColor;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _titleController = TextEditingController(text: ex.title);
      _notesController = TextEditingController(text: ex.notes);
      _dayOfWeek = ex.dayOfWeek.clamp(1, 7);
      _startTime =
          TimeOfDay(hour: ex.startMinute ~/ 60, minute: ex.startMinute % 60);
      _endTime = TimeOfDay(
        hour: (ex.endMinute ~/ 60).clamp(0, 23),
        minute: ex.endMinute >= 1440 ? 59 : ex.endMinute % 60,
      );
      _selectedColor = ex.color;
    } else {
      _titleController = TextEditingController();
      _notesController = TextEditingController();
      _dayOfWeek = widget.initialDayOfWeek.clamp(1, 7);
      _startTime = TimeOfDay(hour: widget.initialHour.clamp(0, 23), minute: 0);
      _endTime = _addMinutes(_startTime, 60);
      _selectedColor = _blockColors.first;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  TimeOfDay _addMinutes(TimeOfDay base, int add) {
    final total = (base.hour * 60 + base.minute + add).clamp(1, 1439);
    return TimeOfDay(hour: total ~/ 60, minute: total % 60);
  }

  int _toMinutes(TimeOfDay t) => t.hour * 60 + t.minute;

  String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
      initialEntryMode: TimePickerEntryMode.input,
      helpText: isStart ? 'Hora de inicio' : 'Hora de fin',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;

    setState(() {
      if (isStart) {
        final prevDur =
            (_toMinutes(_endTime) - _toMinutes(_startTime)).clamp(15, 720);
        _startTime = picked;
        _endTime = _addMinutes(picked, prevDur);
      } else {
        _endTime = picked;
      }
      _error = null;
    });
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Introduce un nombre para el bloque.');
      return;
    }
    final startMin = _toMinutes(_startTime);
    final endMin = _toMinutes(_endTime);
    if (endMin <= startMin) {
      setState(
        () => _error = 'La hora de fin debe ser posterior a la hora de inicio.',
      );
      return;
    }

    setState(() => _saving = true);
    await widget.onSave(
      WeeklyScheduleBlocksCompanion(
        id: Value(widget.existing?.id ?? AppDatabase.newId()),
        dayOfWeek: Value(_dayOfWeek),
        startMinute: Value(startMin),
        endMinute: Value(endMin),
        title: Value(title),
        notes: Value(_notesController.text.trim()),
        color: Value(_selectedColor),
        updatedAt: Value(AppDatabase.nowUtcMs()),
        deletedAt: const Value(null),
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final dur = (_toMinutes(_endTime) - _toMinutes(_startTime)).clamp(0, 1440);

    return AlertDialog(
      title: Text(isEditing ? 'Editar bloque semanal' : 'Nuevo bloque semanal'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<int>(
                initialValue: _dayOfWeek,
                decoration: const InputDecoration(
                  labelText: 'Día de la semana',
                  prefixIcon: Icon(Icons.calendar_view_week, size: 18),
                ),
                items: [
                  for (var i = 0; i < widget.weekdayNames.length; i++)
                    DropdownMenuItem(
                      value: i + 1,
                      child: Text(widget.weekdayNames[i]),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _dayOfWeek = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _titleController,
                autofocus: !isEditing,
                decoration: const InputDecoration(
                  labelText: 'Actividad / Bloque',
                  hintText: 'Ej: Trabajo, Gimnasio, Clases...',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notesController,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Nota (opcional)',
                  hintText: 'Detalles breves...',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(isStart: true),
                      icon: const Icon(Icons.schedule, size: 16),
                      label: Text('Inicio: ${_formatTime(_startTime)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(isStart: false),
                      icon: const Icon(Icons.schedule_send, size: 16),
                      label: Text('Fin: ${_formatTime(_endTime)}'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in const [
                    (label: '+30m', minutes: 30),
                    (label: '+1h', minutes: 60),
                    (label: '+1h30', minutes: 90),
                    (label: '+2h', minutes: 120),
                  ])
                    ChoiceChip(
                      label: Text(preset.label),
                      selected: dur == preset.minutes,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() {
                        _endTime = _addMinutes(_startTime, preset.minutes);
                        _error = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in _blockColors)
                    InkWell(
                      onTap: () => setState(() => _selectedColor = c),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: _selectedColor == c
                              ? Border.all(
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                  width: 2.5,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (widget.onDelete != null)
          TextButton(
            onPressed: _saving
                ? null
                : () async {
                    setState(() => _saving = true);
                    await widget.onDelete!();
                    if (context.mounted) Navigator.of(context).pop();
                  },
            child: const Text('Eliminar'),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
