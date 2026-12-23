import 'package:agenda/core/database/app_database.dart';
import 'package:agenda/features/calendar/domain/recurrence_engine.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CalendarDateUtils', () {
    test('monthGridDays devuelve siempre 42 días empezando en lunes', () {
      final days = CalendarDateUtils.monthGridDays(DateTime(2026, 12, 1));
      expect(days.length, 42);
      expect(days.first.weekday, DateTime.monday);
      expect(days.last.weekday, DateTime.sunday);
    });

    test('addMonthsClamped ajusta fin de mes en años normales y bisiestos', () {
      final jan31 = DateTime(2026, 1, 31, 10, 30);
      expect(
        CalendarDateUtils.addMonthsClamped(jan31, 1),
        DateTime(2026, 2, 28, 10, 30),
      );

      final jan31Leap = DateTime(2028, 1, 31, 10, 30);
      expect(
        CalendarDateUtils.addMonthsClamped(jan31Leap, 1),
        DateTime(2028, 2, 29, 10, 30),
      );
    });
  });

  group('CalendarRecurrenceEngine', () {
    CalendarItem makeItem({
      required DateTime startLocal,
      Duration duration = const Duration(hours: 1),
      String recurrenceType = 'none',
      int interval = 1,
      DateTime? untilLocal,
      int? deletedAt,
    }) {
      final startUtc = startLocal.toUtc().millisecondsSinceEpoch;
      final endUtc = startLocal.add(duration).toUtc().millisecondsSinceEpoch;
      return CalendarItem(
        id: 'item-1',
        type: 'event',
        title: 'Prueba',
        description: '',
        location: null,
        startAt: startUtc,
        endAt: endUtc,
        allDay: false,
        color: 0xFF4F46E5,
        isCompleted: false,
        recurrenceType: recurrenceType,
        recurrenceInterval: interval,
        recurrenceUntil: untilLocal?.toUtc().millisecondsSinceEpoch,
        reminderMinutes: null,
        updatedAt: startUtc,
        deletedAt: deletedAt,
      );
    }

    test('expande recurrencia diaria con intervalo 2 y fecha límite', () {
      final item = makeItem(
        startLocal: DateTime(2026, 12, 1, 9, 0),
        recurrenceType: 'daily',
        interval: 2,
        untilLocal: DateTime(2026, 12, 6, 23, 59),
      );

      final expanded = CalendarRecurrenceEngine.expandItems(
        [item],
        rangeStart: DateTime(2026, 12, 1),
        rangeEnd: DateTime(2026, 12, 10),
      );

      expect(
        expanded.map((o) => o.start.day).toList(),
        [1, 3, 5],
      );
    });

    test('expande recurrencia semanal saltando correctamente al rango visible', () {
      final item = makeItem(
        startLocal: DateTime(2026, 1, 5, 18, 0), // Lunes
        recurrenceType: 'weekly',
        interval: 1,
      );

      final expanded = CalendarRecurrenceEngine.expandItems(
        [item],
        rangeStart: DateTime(2026, 12, 1),
        rangeEnd: DateTime(2026, 12, 31),
      );

      expect(expanded.map((o) => o.start.day).toList(), [7, 14, 21, 28]);
      expect(expanded.every((o) => o.start.weekday == DateTime.monday), isTrue);
    });

    test('expande recurrencia mensual en día 31 ajustando febrero y abril', () {
      final item = makeItem(
        startLocal: DateTime(2026, 1, 31, 12, 0),
        recurrenceType: 'monthly',
      );

      final expanded = CalendarRecurrenceEngine.expandItems(
        [item],
        rangeStart: DateTime(2026, 1, 1),
        rangeEnd: DateTime(2026, 4, 30),
      );

      expect(
        expanded.map((o) => '${o.start.month}-${o.start.day}').toList(),
        ['1-31', '2-28', '3-31', '4-30'],
      );
    });

    test('ignora elementos borrados lógicamente', () {
      final deleted = makeItem(
        startLocal: DateTime(2026, 12, 23, 10, 0),
        deletedAt: DateTime(2026, 12, 23, 11, 0).toUtc().millisecondsSinceEpoch,
      );
      final expanded = CalendarRecurrenceEngine.expandItems(
        [deleted],
        rangeStart: DateTime(2026, 12, 1),
        rangeEnd: DateTime(2026, 12, 31),
      );
      expect(expanded, isEmpty);
    });
  });

  group('SQLite estilos y fondos por celda', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('guarda y restablece colores personalizados del calendario', () async {
      await db.upsertCalendarStyleSettings(
        textColor: 0xFF111827,
        numberColor: 0xFF4F46E5,
        gridLineColor: 0xFFDC2626,
      );
      final saved = await db.watchCalendarStyleSettings().first;
      expect(saved?.textColor, 0xFF111827);
      expect(saved?.numberColor, 0xFF4F46E5);
      expect(saved?.gridLineColor, 0xFFDC2626);

      await db.resetCalendarStyleSettings();
      final reset = await db.watchCalendarStyleSettings().first;
      expect(reset?.textColor, isNull);
      expect(reset?.numberColor, isNull);
      expect(reset?.gridLineColor, isNull);
    });

    test('guarda y elimina lógicamente fondo individual de celda mensual', () async {
      await db.upsertCalendarDayBackground(
        dateKey: '2026-12-25',
        mediaId: 'media-navidad',
        overlayOpacity: 0.4,
      );
      final active = await db.watchActiveCalendarDayBackgrounds().first;
      expect(active.length, 1);
      expect(active.first.dateKey, '2026-12-25');
      expect(active.first.mediaId, 'media-navidad');

      await db.softDeleteCalendarDayBackground('2026-12-25');
      final afterDelete = await db.watchActiveCalendarDayBackgrounds().first;
      expect(afterDelete, isEmpty);
    });
  });
}
