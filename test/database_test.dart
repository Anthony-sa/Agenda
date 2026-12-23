import 'package:agenda/core/database/app_database.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('CalendarItems: inserción, consulta activa y borrado lógico (soft delete)', () async {
    final now = AppDatabase.nowUtcMs();
    final eventId = AppDatabase.newId();
    final taskId = AppDatabase.newId();

    await db.upsertCalendarItem(
      CalendarItemsCompanion.insert(
        id: eventId,
        type: 'event',
        title: 'Reunión de prueba',
        startAt: now,
        endAt: Value(now + 3600000),
        color: 0xFF4F46E5,
        updatedAt: now,
      ),
    );

    await db.upsertCalendarItem(
      CalendarItemsCompanion.insert(
        id: taskId,
        type: 'task',
        title: 'Comprar pan',
        startAt: now + 7200000,
        color: 0xFF10B981,
        updatedAt: now,
      ),
    );

    final active = await db.getActiveCalendarItems();
    expect(active.length, 2);
    expect(active.first.id, eventId);

    await db.softDeleteCalendarItem(eventId);

    final activeAfterDelete = await db.getActiveCalendarItems();
    expect(activeAfterDelete.length, 1);
    expect(activeAfterDelete.first.id, taskId);

    // El registro borrado lógicamente sigue existiendo con deletedAt para sincronizar.
    final rawDeleted = await (db.select(db.calendarItems)
          ..where((t) => t.id.equals(eventId)))
        .getSingle();
    expect(rawDeleted.deletedAt, isNotNull);
  });

  test('WeeklyScheduleBlocks: ordenación por día y minuto + borrado lógico', () async {
    final now = AppDatabase.nowUtcMs();
    final b1 = AppDatabase.newId();
    final b2 = AppDatabase.newId();

    await db.upsertWeeklyBlock(
      WeeklyScheduleBlocksCompanion.insert(
        id: b1,
        dayOfWeek: 3, // Miércoles
        startMinute: 600,
        endMinute: 690,
        title: 'Gimnasio',
        color: 0xFFF59E0B,
        updatedAt: now,
      ),
    );
    await db.upsertWeeklyBlock(
      WeeklyScheduleBlocksCompanion.insert(
        id: b2,
        dayOfWeek: 1, // Lunes
        startMinute: 540,
        endMinute: 660,
        title: 'Estudio',
        color: 0xFF3B82F6,
        updatedAt: now,
      ),
    );

    final blocks = await db.getActiveWeeklyBlocks();
    expect(blocks.map((b) => b.id).toList(), [b2, b1]);

    await db.softDeleteWeeklyBlock(b2);
    final afterDelete = await db.getActiveWeeklyBlocks();
    expect(afterDelete.map((b) => b.id).toList(), [b1]);
  });

  test('Notes y Tags: relación N:M y borrado lógico', () async {
    final now = AppDatabase.nowUtcMs();
    final noteId = AppDatabase.newId();
    final tagPersonal = AppDatabase.newId();
    final tagIdeas = AppDatabase.newId();

    await db.upsertNote(
      NotesCompanion.insert(
        id: noteId,
        title: 'Lista de lectura',
        content: const Value('Libro 1\nLibro 2'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.upsertTag(
      TagsCompanion.insert(id: tagPersonal, name: 'Personal', updatedAt: now),
    );
    await db.upsertTag(
      TagsCompanion.insert(id: tagIdeas, name: 'Ideas', updatedAt: now),
    );

    await db.attachTagToNote(noteId: noteId, tagId: tagPersonal);
    await db.attachTagToNote(noteId: noteId, tagId: tagIdeas);

    final tags = await db.getTagsForNote(noteId);
    expect(tags.map((t) => t.name).toSet(), {'Personal', 'Ideas'});

    await db.softDeleteNote(noteId);
    expect(await db.getActiveNotes(), isEmpty);
  });

  test('Wheels y WheelItems: creación y consulta de elementos activos', () async {
    final now = AppDatabase.nowUtcMs();
    final wheelId = AppDatabase.newId();

    await db.upsertWheel(
      WheelsCompanion.insert(
        id: wheelId,
        name: 'Qué cenar',
        updatedAt: now,
      ),
    );
    await db.upsertWheelItem(
      WheelItemsCompanion.insert(
        id: AppDatabase.newId(),
        wheelId: wheelId,
        label: 'Pizza',
        color: 0xFFEF4444,
        updatedAt: now,
      ),
    );
    await db.upsertWheelItem(
      WheelItemsCompanion.insert(
        id: AppDatabase.newId(),
        wheelId: wheelId,
        label: 'Tacos',
        color: 0xFF10B981,
        updatedAt: now,
      ),
    );

    final wheels = await db.getActiveWheels();
    expect(wheels.length, 1);
    final items = await db.getActiveItemsForWheel(wheelId);
    expect(items.map((i) => i.label).toSet(), {'Pizza', 'Tacos'});
  });

  test('SyncMeta y LocalSectionBackgrounds: persistencia local estable', () async {
    final meta1 = await db.getOrCreateSyncMeta();
    final meta2 = await db.getOrCreateSyncMeta();
    expect(meta1.deviceId, isNotEmpty);
    expect(meta1.deviceId, meta2.deviceId);

    await db.setLocalSectionBackground(
      sectionKey: 'global',
      imagePath: '/tmp/fondo.jpg',
      overlayOpacity: 0.5,
    );
    final backgrounds = await db.select(db.localSectionBackgrounds).get();
    expect(backgrounds.length, 1);
    expect(backgrounds.first.sectionKey, 'global');
    expect(backgrounds.first.overlayOpacity, 0.5);
  });
}
