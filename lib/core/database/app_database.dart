import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

import 'tables/calendar_tables.dart';
import 'tables/local_tables.dart';
import 'tables/notes_tables.dart';
import 'tables/wheel_tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    CalendarItems,
    WeeklyScheduleBlocks,
    CalendarDayBackgrounds,
    CalendarStyleSettings,
    Notes,
    Tags,
    NoteTags,
    Wheels,
    WheelItems,
    LocalSectionBackgrounds,
    SyncMeta,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  static const _uuid = Uuid();

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'agenda_db');
  }

  static int nowUtcMs() => DateTime.now().toUtc().millisecondsSinceEpoch;
  static String newId() => _uuid.v4();

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  // ---------------------------------------------------------------------------
  // Operaciones base de Calendario
  // ---------------------------------------------------------------------------

  Future<void> upsertCalendarItem(CalendarItemsCompanion item) {
    return into(calendarItems).insertOnConflictUpdate(item);
  }

  Future<List<CalendarItem>> getActiveCalendarItems() {
    return (select(calendarItems)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.startAt)]))
        .get();
  }

  Stream<List<CalendarItem>> watchActiveCalendarItems() {
    return (select(calendarItems)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.startAt)]))
        .watch();
  }

  Future<void> toggleTaskCompleted(String id, bool isCompleted) async {
    final now = nowUtcMs();
    await (update(calendarItems)..where((t) => t.id.equals(id))).write(
      CalendarItemsCompanion(
        isCompleted: Value(isCompleted),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> softDeleteCalendarItem(String id) async {
    final now = nowUtcMs();
    await (update(calendarItems)..where((t) => t.id.equals(id))).write(
      CalendarItemsCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Operaciones de Estilos y Fondos por Celda del Calendario
  // ---------------------------------------------------------------------------

  Stream<CalendarStyleSetting?> watchCalendarStyleSettings() {
    return (select(calendarStyleSettings)
          ..where((t) => t.id.equals('default')))
        .watchSingleOrNull();
  }

  Future<void> upsertCalendarStyleSettings({
    int? textColor,
    int? numberColor,
    int? gridLineColor,
  }) {
    return into(calendarStyleSettings).insertOnConflictUpdate(
      CalendarStyleSettingsCompanion(
        id: const Value('default'),
        textColor: Value(textColor),
        numberColor: Value(numberColor),
        gridLineColor: Value(gridLineColor),
        updatedAt: Value(nowUtcMs()),
      ),
    );
  }

  Future<void> resetCalendarStyleSettings() {
    return upsertCalendarStyleSettings(
      textColor: null,
      numberColor: null,
      gridLineColor: null,
    );
  }

  Stream<List<CalendarDayBackground>> watchActiveCalendarDayBackgrounds() {
    return (select(calendarDayBackgrounds)
          ..where((t) => t.deletedAt.isNull()))
        .watch();
  }

  Future<void> upsertCalendarDayBackground({
    required String dateKey,
    required String mediaId,
    double overlayOpacity = 0.35,
  }) async {
    final existing = await (select(calendarDayBackgrounds)
          ..where((t) => t.dateKey.equals(dateKey)))
        .getSingleOrNull();
    final now = nowUtcMs();
    if (existing != null) {
      await (update(calendarDayBackgrounds)
            ..where((t) => t.id.equals(existing.id)))
          .write(
        CalendarDayBackgroundsCompanion(
          mediaId: Value(mediaId),
          overlayOpacity: Value(overlayOpacity),
          deletedAt: const Value(null),
          updatedAt: Value(now),
        ),
      );
      return;
    }
    await into(calendarDayBackgrounds).insert(
      CalendarDayBackgroundsCompanion.insert(
        id: newId(),
        dateKey: dateKey,
        mediaId: mediaId,
        overlayOpacity: Value(overlayOpacity),
        updatedAt: now,
      ),
    );
  }

  Future<void> softDeleteCalendarDayBackground(String dateKey) async {
    final now = nowUtcMs();
    await (update(calendarDayBackgrounds)
          ..where((t) => t.dateKey.equals(dateKey)))
        .write(
      CalendarDayBackgroundsCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Operaciones base de Horario Semanal Estándar
  // ---------------------------------------------------------------------------

  Future<void> upsertWeeklyBlock(WeeklyScheduleBlocksCompanion block) {
    return into(weeklyScheduleBlocks).insertOnConflictUpdate(block);
  }

  Future<List<WeeklyScheduleBlock>> getActiveWeeklyBlocks() {
    return (select(weeklyScheduleBlocks)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.dayOfWeek),
            (t) => OrderingTerm.asc(t.startMinute),
          ]))
        .get();
  }

  Stream<List<WeeklyScheduleBlock>> watchActiveWeeklyBlocks() {
    return (select(weeklyScheduleBlocks)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.dayOfWeek),
            (t) => OrderingTerm.asc(t.startMinute),
          ]))
        .watch();
  }

  Future<void> softDeleteWeeklyBlock(String id) async {
    final now = nowUtcMs();
    await (update(weeklyScheduleBlocks)..where((t) => t.id.equals(id))).write(
      WeeklyScheduleBlocksCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Operaciones base de Notas y Etiquetas
  // ---------------------------------------------------------------------------

  Future<void> upsertNote(NotesCompanion note) {
    return into(notes).insertOnConflictUpdate(note);
  }

  Future<List<Note>> getActiveNotes() {
    return (select(notes)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
  }

  Future<void> softDeleteNote(String id) async {
    final now = nowUtcMs();
    await (update(notes)..where((t) => t.id.equals(id))).write(
      NotesCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> upsertTag(TagsCompanion tag) {
    return into(tags).insertOnConflictUpdate(tag);
  }

  Future<List<Tag>> getActiveTags() {
    return (select(tags)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Future<void> attachTagToNote({
    required String noteId,
    required String tagId,
  }) async {
    final existing = await (select(noteTags)
          ..where((t) => t.noteId.equals(noteId) & t.tagId.equals(tagId)))
        .getSingleOrNull();
    final now = nowUtcMs();
    if (existing != null) {
      await (update(noteTags)..where((t) => t.id.equals(existing.id))).write(
        NoteTagsCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(now),
        ),
      );
      return;
    }
    await into(noteTags).insert(
      NoteTagsCompanion.insert(
        id: newId(),
        noteId: noteId,
        tagId: tagId,
        updatedAt: now,
      ),
    );
  }

  Future<List<Tag>> getTagsForNote(String noteId) async {
    final query = select(tags).join([
      innerJoin(noteTags, noteTags.tagId.equalsExp(tags.id)),
    ])
      ..where(
        noteTags.noteId.equals(noteId) &
            noteTags.deletedAt.isNull() &
            tags.deletedAt.isNull(),
      );
    final rows = await query.get();
    return rows.map((row) => row.readTable(tags)).toList();
  }

  // ---------------------------------------------------------------------------
  // Operaciones base de Ruletas
  // ---------------------------------------------------------------------------

  Future<void> upsertWheel(WheelsCompanion wheel) {
    return into(wheels).insertOnConflictUpdate(wheel);
  }

  Future<void> upsertWheelItem(WheelItemsCompanion item) {
    return into(wheelItems).insertOnConflictUpdate(item);
  }

  Future<List<Wheel>> getActiveWheels() {
    return (select(wheels)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Future<List<WheelItem>> getActiveItemsForWheel(String wheelId) {
    return (select(wheelItems)
          ..where((t) => t.wheelId.equals(wheelId) & t.deletedAt.isNull()))
        .get();
  }

  // ---------------------------------------------------------------------------
  // Operaciones locales de Fondos por Sección y SyncMeta
  // ---------------------------------------------------------------------------

  Stream<List<LocalSectionBackground>> watchLocalBackgrounds() {
    return select(localSectionBackgrounds).watch();
  }

  Future<void> setLocalSectionBackground({
    required String sectionKey,
    required String? imagePath,
    double overlayOpacity = 0.45,
  }) {
    return into(localSectionBackgrounds).insertOnConflictUpdate(
      LocalSectionBackgroundsCompanion(
        sectionKey: Value(sectionKey),
        imagePath: Value(imagePath),
        overlayOpacity: Value(overlayOpacity),
        updatedAt: Value(nowUtcMs()),
      ),
    );
  }

  Future<SyncMetaData> getOrCreateSyncMeta() async {
    final existing = await (select(syncMeta)
          ..where((t) => t.id.equals('default')))
        .getSingleOrNull();
    if (existing != null) return existing;
    final created = SyncMetaCompanion.insert(
      id: 'default',
      deviceId: newId(),
    );
    await into(syncMeta).insert(created);
    return (select(syncMeta)..where((t) => t.id.equals('default'))).getSingle();
  }
}
