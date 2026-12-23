import 'package:agenda/core/database/app_database.dart';
import 'package:agenda/core/notifications/notification_service.dart';
import 'package:agenda/features/calendar/presentation/calendar_providers.dart';
import 'package:agenda/features/calendar/presentation/widgets/calendar_item_form_dialog.dart';
import 'package:agenda/features/calendar/presentation/widgets/weekly_schedule_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_ES');
  });

  group('NotificationService.planUpcomingReminders', () {
    CalendarItem buildItem({
      required String id,
      required String title,
      required DateTime startLocal,
      String type = 'event',
      bool isCompleted = false,
      String recurrenceType = 'none',
      int? reminderMinutes = 10,
      int? deletedAt,
    }) {
      final startMs = startLocal.toUtc().millisecondsSinceEpoch;
      final endMs = startLocal
          .add(const Duration(hours: 1))
          .toUtc()
          .millisecondsSinceEpoch;
      return CalendarItem(
        id: id,
        type: type,
        title: title,
        description: 'Apunte rápido',
        location: null,
        startAt: startMs,
        endAt: endMs,
        allDay: false,
        color: 0xFF4F46E5,
        isCompleted: isCompleted,
        recurrenceType: recurrenceType,
        recurrenceInterval: 1,
        recurrenceUntil: null,
        reminderMinutes: reminderMinutes,
        updatedAt: startMs,
        deletedAt: deletedAt,
      );
    }

    test('programa recordatorios futuros con el adelanto exacto e ignora completados/pasados',
        () {
      final now = DateTime(2026, 12, 23, 10, 0);

      final futureEvent = buildItem(
        id: 'e1',
        title: 'Reunión',
        startLocal: DateTime(2026, 12, 23, 11, 30),
        reminderMinutes: 15,
      );
      final completedTask = buildItem(
        id: 't1',
        title: 'Tarea ya hecha',
        type: 'task',
        isCompleted: true,
        startLocal: DateTime(2026, 12, 23, 12, 0),
        reminderMinutes: 10,
      );
      final pastReminder = buildItem(
        id: 'e2',
        title: 'Ya pasó el aviso',
        startLocal: DateTime(2026, 12, 23, 10, 5),
        reminderMinutes: 10, // habría sonado a las 09:55
      );
      final noReminder = buildItem(
        id: 'e3',
        title: 'Sin aviso',
        startLocal: DateTime(2026, 12, 23, 14, 0),
        reminderMinutes: null,
      );

      final planned = NotificationService.planUpcomingReminders(
        [futureEvent, completedTask, pastReminder, noReminder],
        now: now,
      );

      expect(planned.length, 1);
      expect(planned.first.itemId, 'e1');
      expect(planned.first.fireAt, DateTime(2026, 12, 23, 11, 15));
      expect(planned.first.body, contains('Apunte rápido'));
    });

    test('expande recordatorios para eventos semanales en el horizonte de 30 días',
        () {
      final now = DateTime(2026, 12, 1, 8, 0);
      final weekly = buildItem(
        id: 'w1',
        title: 'Clase semanal',
        startLocal: DateTime(2026, 12, 1, 18, 0),
        recurrenceType: 'weekly',
        reminderMinutes: 30,
      );

      final planned = NotificationService.planUpcomingReminders(
        [weekly],
        now: now,
        horizonDays: 28,
      );

      expect(planned.length, greaterThanOrEqualTo(4));
      expect(planned.first.fireAt, DateTime(2026, 12, 1, 17, 30));
    });
  });

  group('Horario Semanal Estándar y Recurrencia en UI', () {
    testWidgets(
        'WeeklyScheduleDialog muestra bloques independientes y abre formulario de nuevo bloque',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final sampleBlock = WeeklyScheduleBlock(
        id: 'wb-1',
        dayOfWeek: 2, // Martes
        startMinute: 9 * 60 + 15,
        endMinute: 10 * 60 + 45,
        title: 'Entrenamiento habitual',
        notes: 'Zona cardio',
        color: 0xFF0D9488,
        updatedAt: 1000,
        deletedAt: null,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            weeklyScheduleBlocksProvider
                .overrideWith((ref) => Stream.value([sampleBlock])),
            calendarStyleSettingsProvider
                .overrideWith((ref) => Stream.value(null)),
          ],
          child: MaterialApp(
            locale: const Locale('es', 'ES'),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            supportedLocales: const [Locale('es', 'ES')],
            home: const Scaffold(body: WeeklyScheduleDialog()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Horario semanal estándar'), findsOneWidget);
      expect(find.text('Entrenamiento habitual'), findsOneWidget);
      expect(find.text('Lun'), findsOneWidget);
      expect(find.text('Dom'), findsOneWidget);

      await tester.tap(find.text('Bloque'));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo bloque semanal'), findsOneWidget);
    });

    testWidgets(
        'CalendarItemFormDialog guarda repetición semanal y recordatorio de 10 minutos antes',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      CalendarItemsCompanion? saved;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('es', 'ES'),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('es', 'ES')],
          home: Scaffold(
            body: CalendarItemFormDialog(
              initialDate: DateTime(2026, 12, 23),
              initialHour: 9,
              initialMinute: 12,
              onSave: (companion) async {
                saved = companion;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Título'),
        'Gimnasio',
      );

      // Seleccionar repetición Semanal
      await tester.ensureVisible(find.byKey(const Key('recurrence_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('recurrence_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semanal').last);
      await tester.pumpAndSettle();

      // Seleccionar recordatorio 10 minutos antes
      await tester.ensureVisible(find.byKey(const Key('reminder_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reminder_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10 minutos antes').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.recurrenceType.value, 'weekly');
      expect(saved!.reminderMinutes.value, 10);
    });
  });
}
