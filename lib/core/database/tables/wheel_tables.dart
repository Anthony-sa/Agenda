import 'package:drift/drift.dart';

/// Listas/ruletas guardables de la sección Aburrimiento.
class Wheels extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  BoolColumn get autoExclude => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Elementos individuales dentro de cada ruleta.
class WheelItems extends Table {
  TextColumn get id => text()();
  TextColumn get wheelId => text().references(Wheels, #id)();
  TextColumn get label => text()();
  IntColumn get color => integer()(); // ARGB int
  BoolColumn get isExcluded => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
