import 'package:drift/drift.dart' show Value;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/database/app_database.dart';

/// Formulario completo para crear o editar un Evento o Tarea con:
/// - Hora de inicio y fin personalizable al minuto exacto (ej. 09:12)
/// - Nota de texto plano opcional (campo [description]) y ubicación
/// - Recurrencia (diaria, semanal, mensual + intervalo + fecha fin opcional)
/// - Recordatorio con notificación local (Android y Windows)
class CalendarItemFormDialog extends StatefulWidget {
  const CalendarItemFormDialog({
    super.key,
    required this.initialDate,
    this.initialHour = 9,
    this.initialMinute = 0,
    this.existingItem,
    required this.onSave,
  });

  final DateTime initialDate;
  final int initialHour;
  final int initialMinute;
  final CalendarItem? existingItem;
  final Future<void> Function(CalendarItemsCompanion companion) onSave;

  @override
  State<CalendarItemFormDialog> createState() => _CalendarItemFormDialogState();
}

class _CalendarItemFormDialogState extends State<CalendarItemFormDialog> {
  static const List<int> _eventColors = [
    0xFF4F46E5,
    0xFF2563EB,
    0xFF0D9488,
    0xFF16A34A,
    0xFFCA8A04,
    0xFFEA580C,
    0xFFDC2626,
    0xFF9333EA,
  ];

  static const List<({int? minutes, String label})> _reminderOptions = [
    (minutes: null, label: 'Sin recordatorio'),
    (minutes: 0, label: 'A la hora exacta'),
    (minutes: 10, label: '10 minutos antes'),
    (minutes: 30, label: '30 minutos antes'),
    (minutes: 60, label: '1 hora antes'),
    (minutes: 1440, label: '1 día antes'),
  ];

  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  late final TextEditingController _locationController;

  late String _type;
  late DateTime _selectedDate;
  late bool _allDay;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late int _selectedColor;
  late String _recurrenceType;
  late int _recurrenceInterval;
  DateTime? _recurrenceUntil;
  int? _reminderMinutes;

  String? _validationError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingItem;
    if (existing != null) {
      final startLocal =
          DateTime.fromMillisecondsSinceEpoch(existing.startAt, isUtc: true)
              .toLocal();
      final endLocal = existing.endAt != null
          ? DateTime.fromMillisecondsSinceEpoch(existing.endAt!, isUtc: true)
              .toLocal()
          : startLocal.add(const Duration(hours: 1));

      _titleController = TextEditingController(text: existing.title);
      _noteController = TextEditingController(text: existing.description);
      _locationController = TextEditingController(text: existing.location ?? '');
      _type = existing.type;
      _selectedDate =
          DateTime(startLocal.year, startLocal.month, startLocal.day);
      _allDay = existing.allDay;
      _startTime = TimeOfDay(hour: startLocal.hour, minute: startLocal.minute);
      _endTime = TimeOfDay(hour: endLocal.hour, minute: endLocal.minute);
      _selectedColor = existing.color;
      _recurrenceType = existing.recurrenceType;
      _recurrenceInterval =
          existing.recurrenceInterval < 1 ? 1 : existing.recurrenceInterval;
      _recurrenceUntil = existing.recurrenceUntil != null
          ? DateTime.fromMillisecondsSinceEpoch(
              existing.recurrenceUntil!,
              isUtc: true,
            ).toLocal()
          : null;
      _reminderMinutes = existing.reminderMinutes;
    } else {
      _titleController = TextEditingController();
      _noteController = TextEditingController();
      _locationController = TextEditingController();
      _type = 'event';
      _selectedDate = DateTime(
        widget.initialDate.year,
        widget.initialDate.month,
        widget.initialDate.day,
      );
      _allDay = false;
      _startTime = TimeOfDay(
        hour: widget.initialHour.clamp(0, 23),
        minute: widget.initialMinute.clamp(0, 59),
      );
      _endTime = _addMinutesToTimeOfDay(_startTime, 60);
      _selectedColor = _eventColors.first;
      _recurrenceType = 'none';
      _recurrenceInterval = 1;
      _recurrenceUntil = null;
      _reminderMinutes = null;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  TimeOfDay _addMinutesToTimeOfDay(TimeOfDay base, int addMinutes) {
    final total = (base.hour * 60 + base.minute + addMinutes).clamp(1, 1439);
    return TimeOfDay(hour: total ~/ 60, minute: total % 60);
  }

  int _toMinutes(TimeOfDay t) => t.hour * 60 + t.minute;

  String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _pickRecurrenceUntil() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _recurrenceUntil ?? _selectedDate.add(const Duration(days: 30)),
      firstDate: _selectedDate,
      lastDate: DateTime(2100),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(() {
        _recurrenceUntil =
            DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
      });
    }
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
      initialEntryMode: TimePickerEntryMode.input,
      helpText: 'Hora de inicio (ej. 09:12)',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) {
      final previousDuration =
          (_toMinutes(_endTime) - _toMinutes(_startTime)).clamp(15, 720);
      setState(() {
        _startTime = picked;
        _endTime = _addMinutesToTimeOfDay(picked, previousDuration);
        _validationError = null;
      });
    }
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
      initialEntryMode: TimePickerEntryMode.input,
      helpText: 'Hora de fin',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _endTime = picked;
        _validationError = null;
      });
    }
  }

  String _intervalUnitLabel() => switch (_recurrenceType) {
        'daily' => _recurrenceInterval == 1 ? 'día' : 'días',
        'weekly' => _recurrenceInterval == 1 ? 'semana' : 'semanas',
        'monthly' => _recurrenceInterval == 1 ? 'mes' : 'meses',
        _ => '',
      };

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _validationError = 'Introduce un título.');
      return;
    }

    if (!_allDay && _toMinutes(_endTime) <= _toMinutes(_startTime)) {
      setState(
        () => _validationError =
            'La hora de fin debe ser posterior a la hora de inicio.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _validationError = null;
    });

    final startLocal = _allDay
        ? DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day)
        : DateTime(
            _selectedDate.year,
            _selectedDate.month,
            _selectedDate.day,
            _startTime.hour,
            _startTime.minute,
          );
    final endLocal = _allDay
        ? DateTime(
            _selectedDate.year,
            _selectedDate.month,
            _selectedDate.day,
            23,
            59,
          )
        : DateTime(
            _selectedDate.year,
            _selectedDate.month,
            _selectedDate.day,
            _endTime.hour,
            _endTime.minute,
          );

    final existing = widget.existingItem;
    final cleanLocation = _locationController.text.trim();
    final companion = CalendarItemsCompanion(
      id: Value(existing?.id ?? AppDatabase.newId()),
      type: Value(_type),
      title: Value(title),
      description: Value(_noteController.text.trim()),
      location: Value(cleanLocation.isEmpty ? null : cleanLocation),
      startAt: Value(startLocal.toUtc().millisecondsSinceEpoch),
      endAt: Value(endLocal.toUtc().millisecondsSinceEpoch),
      allDay: Value(_allDay),
      color: Value(_selectedColor),
      isCompleted: Value(existing?.isCompleted ?? false),
      recurrenceType: Value(_recurrenceType),
      recurrenceInterval:
          Value(_recurrenceType == 'none' ? 1 : _recurrenceInterval),
      recurrenceUntil: Value(
        _recurrenceType == 'none'
            ? null
            : _recurrenceUntil?.toUtc().millisecondsSinceEpoch,
      ),
      reminderMinutes: Value(_reminderMinutes),
      updatedAt: Value(AppDatabase.nowUtcMs()),
      deletedAt: const Value(null),
    );

    await widget.onSave(companion);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingItem != null;
    final dateLabel =
        DateFormat('EEE, d MMM yyyy', 'es_ES').format(_selectedDate);
    final durationMin =
        (_toMinutes(_endTime) - _toMinutes(_startTime)).clamp(0, 1440);

    return AlertDialog(
      title: Text(isEditing ? 'Editar elemento' : 'Nuevo elemento'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'event',
                    label: Text('Evento'),
                    icon: Icon(Icons.event),
                  ),
                  ButtonSegment(
                    value: 'task',
                    label: Text('Tarea'),
                    icon: Icon(Icons.check_box_outlined),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleController,
                autofocus: !isEditing,
                decoration: const InputDecoration(
                  labelText: 'Título',
                  hintText: 'Ej: Cita médica o Comprar entradas',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _noteController,
                minLines: 2,
                maxLines: 4,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                  labelText: 'Nota (opcional)',
                  hintText: 'Añade detalles o apuntes en texto plano...',
                  alignLabelWithHint: true,
                ),
              ),
              if (_type == 'event') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _locationController,
                  decoration: const InputDecoration(
                    labelText: 'Ubicación (opcional)',
                    prefixIcon: Icon(Icons.place_outlined, size: 18),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              // Fecha + Todo el día
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text(dateLabel),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Todo el día'),
                      Switch(
                        value: _allDay,
                        onChanged: (v) => setState(() {
                          _allDay = v;
                          _validationError = null;
                        }),
                      ),
                    ],
                  ),
                ],
              ),
              if (!_allDay) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('start_time_button'),
                        onPressed: _pickStartTime,
                        icon: const Icon(Icons.schedule, size: 17),
                        label: Text('Inicio: ${_formatTime(_startTime)}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('end_time_button'),
                        onPressed: _pickEndTime,
                        icon: const Icon(Icons.schedule_send, size: 17),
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
                      (label: '+15m', minutes: 15),
                      (label: '+30m', minutes: 30),
                      (label: '+1h', minutes: 60),
                      (label: '+1h30', minutes: 90),
                      (label: '+2h', minutes: 120),
                    ])
                      ChoiceChip(
                        label: Text(preset.label),
                        selected: durationMin == preset.minutes,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) {
                          setState(() {
                            _endTime = _addMinutesToTimeOfDay(
                              _startTime,
                              preset.minutes,
                            );
                            _validationError = null;
                          });
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              // Recurrencia
              DropdownButtonFormField<String>(
                key: const Key('recurrence_dropdown'),
                initialValue: _recurrenceType,
                decoration: const InputDecoration(
                  labelText: 'Repetición',
                  prefixIcon: Icon(Icons.repeat, size: 18),
                ),
                items: const [
                  DropdownMenuItem(value: 'none', child: Text('No se repite')),
                  DropdownMenuItem(value: 'daily', child: Text('Diaria')),
                  DropdownMenuItem(value: 'weekly', child: Text('Semanal')),
                  DropdownMenuItem(value: 'monthly', child: Text('Mensual')),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _recurrenceType = v;
                      if (v == 'none') {
                        _recurrenceInterval = 1;
                        _recurrenceUntil = null;
                      }
                    });
                  }
                },
              ),
              if (_recurrenceType != 'none') ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _recurrenceInterval,
                        decoration: const InputDecoration(labelText: 'Cada'),
                        items: [
                          for (var n = 1; n <= 12; n++)
                            DropdownMenuItem(
                              value: n,
                              child: Text('$n ${_intervalUnitLabel()}'),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _recurrenceInterval = v);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickRecurrenceUntil,
                        icon: const Icon(Icons.event_busy, size: 16),
                        label: Text(
                          _recurrenceUntil == null
                              ? 'Sin fecha fin'
                              : 'Hasta ${DateFormat('dd/MM/yy').format(_recurrenceUntil!)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (_recurrenceUntil != null)
                      IconButton(
                        tooltip: 'Quitar fecha fin',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () =>
                            setState(() => _recurrenceUntil = null),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              // Recordatorio / Notificación local
              DropdownButtonFormField<int?>(
                key: const Key('reminder_dropdown'),
                initialValue: _reminderMinutes,
                decoration: const InputDecoration(
                  labelText: 'Recordatorio',
                  prefixIcon: Icon(Icons.notifications_outlined, size: 18),
                ),
                items: [
                  for (final opt in _reminderOptions)
                    DropdownMenuItem<int?>(
                      value: opt.minutes,
                      child: Text(opt.label),
                    ),
                ],
                onChanged: (v) => setState(() => _reminderMinutes = v),
              ),
              const SizedBox(height: 12),
              // Color
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in _eventColors)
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
              if (_validationError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _validationError!,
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
