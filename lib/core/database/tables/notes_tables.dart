import 'package:drift/drift.dart';

/// Notas de texto plano limpio (inspiradas en JW Library).
class Notes extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get content => text().withDefault(const Constant(''))();
  IntColumn get createdAt => integer()(); // UTC epoch ms
  IntColumn get updatedAt => integer()(); // UTC epoch ms
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Etiquetas definidas por el usuario para organizar y filtrar notas.
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Relación muchos-a-muchos entre notas y etiquetas con UUID propio para sync.
class NoteTags extends Table {
  TextColumn get id => text()();
  TextColumn get noteId => text().references(Notes, #id)();
  TextColumn get tagId => text().references(Tags, #id)();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
