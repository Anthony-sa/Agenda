import 'package:drift/drift.dart';

/// Fondos locales por dispositivo ('global' | 'calendar' | 'notes' | 'wheel').
/// Se mantienen locales para adaptarse a pantallas horizontales (PC) y verticales (móvil).
class LocalSectionBackgrounds extends Table {
  TextColumn get sectionKey => text()();
  TextColumn get imagePath => text().nullable()();
  RealColumn get overlayOpacity => real().withDefault(const Constant(0.45))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {sectionKey};
}

/// Metadatos locales de emparejamiento y última sincronización (no sincronizable).
class SyncMeta extends Table {
  TextColumn get id => text()(); // 'default'
  TextColumn get deviceId => text()();
  IntColumn get lastSyncAt => integer().withDefault(const Constant(0))();
  TextColumn get pairedHost => text().nullable()();
  IntColumn get pairedPort => integer().nullable()();
  TextColumn get pairedToken => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
