import 'package:drift/drift.dart';

/// Eventos y tareas del calendario (diferenciados por [type]: 'event' | 'task').
class CalendarItems extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()(); // 'event' | 'task'
  TextColumn get title => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get location => text().nullable()();
  IntColumn get startAt => integer()(); // UTC epoch ms
  IntColumn get endAt => integer().nullable()(); // UTC epoch ms
  BoolColumn get allDay => boolean().withDefault(const Constant(false))();
  IntColumn get color => integer()(); // ARGB int
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  TextColumn get recurrenceType =>
      text().withDefault(const Constant('none'))(); // 'none'|'daily'|'weekly'|'monthly'
  IntColumn get recurrenceInterval => integer().withDefault(const Constant(1))();
  IntColumn get recurrenceUntil => integer().nullable()(); // UTC epoch ms
  IntColumn get reminderMinutes => integer().nullable()();
  IntColumn get updatedAt => integer()(); // UTC epoch ms
  IntColumn get deletedAt => integer().nullable()(); // Soft delete UTC epoch ms

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Bloques del Horario Semanal Estándar (independiente del calendario real).
class WeeklyScheduleBlocks extends Table {
  TextColumn get id => text()();
  IntColumn get dayOfWeek => integer()(); // 1 (Lunes) .. 7 (Domingo)
  IntColumn get startMinute => integer()(); // 0 .. 1439
  IntColumn get endMinute => integer()(); // 1 .. 1440
  TextColumn get title => text()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get color => integer()(); // ARGB int
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Imágenes de fondo individuales por fecha (YYYY-MM-DD) en la vista mensual.
class CalendarDayBackgrounds extends Table {
  TextColumn get id => text()();
  TextColumn get dateKey => text().unique()(); // 'YYYY-MM-DD'
  TextColumn get mediaId => text()(); // UUID de la miniatura almacenada
  RealColumn get overlayOpacity => real().withDefault(const Constant(0.35))();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Configuración de colores personalizables del calendario (singleton 'default').
class CalendarStyleSettings extends Table {
  TextColumn get id => text()(); // 'default'
  IntColumn get textColor => integer().nullable()(); // ARGB
  IntColumn get numberColor => integer().nullable()(); // ARGB
  IntColumn get gridLineColor => integer().nullable()(); // ARGB
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
