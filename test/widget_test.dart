import 'package:agenda/app.dart';
import 'package:agenda/core/database/app_database.dart';
import 'package:agenda/core/database/database_provider.dart';
import 'package:agenda/features/calendar/presentation/calendar_providers.dart';
import 'package:agenda/features/calendar/presentation/widgets/calendar_item_form_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_ES');
  });

  Widget buildTestApp() => ProviderScope(
        overrides: [
          localBackgroundsStreamProvider
              .overrideWith((ref) => Stream.value(const [])),
          calendarItemsStreamProvider
              .overrideWith((ref) => Stream.value(const [])),
          weeklyScheduleBlocksProvider
              .overrideWith((ref) => Stream.value(const [])),
          calendarStyleSettingsProvider.overrideWith((ref) => Stream.value(null)),
          calendarDayBackgroundsProvider
              .overrideWith((ref) => Stream.value(const {})),
          cellMediaDirProvider.overrideWith((ref) async => null),
        ],
        child: const AgendaApp(),
      );

  testWidgets(
      'Navegación adaptativa en Windows (NavigationRail) y vistas Mes/Semana/Día',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Mes'), findsOneWidget);
    expect(find.text('Semana'), findsOneWidget);
    expect(find.text('Día'), findsOneWidget);

    // Cambiar entre vistas del calendario
    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();
    expect(find.text('09:00'), findsOneWidget);

    await tester.tap(find.text('Día'));
    await tester.pumpAndSettle();
    expect(find.text('09:00'), findsOneWidget);

    // Abrir diálogo de personalización de colores
    await tester.tap(find.byTooltip('Colores del calendario'));
    await tester.pumpAndSettle();
    expect(find.text('Colores del calendario'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    // Navegar a Notas y Ruleta
    await tester.tap(find.text('Notas'));
    await tester.pumpAndSettle();
    expect(find.text('Sección Notas'), findsOneWidget);

    await tester.tap(find.text('Ruleta'));
    await tester.pumpAndSettle();
    expect(find.text('Sección Aburrimiento (Ruleta)'), findsOneWidget);
  });

  testWidgets(
      'Navegación adaptativa en Android (NavigationBar) entre las 3 secciones',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Hoy'), findsOneWidget);

    await tester.tap(find.text('Notas'));
    await tester.pumpAndSettle();
    expect(find.text('Sección Notas'), findsOneWidget);

    await tester.tap(find.text('Ruleta'));
    await tester.pumpAndSettle();
    expect(find.text('Sección Aburrimiento (Ruleta)'), findsOneWidget);
  });

  testWidgets(
      'Formulario de evento/tarea guarda hora al minuto exacto (09:12) y nota de texto plano',
      (WidgetTester tester) async {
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

    expect(find.text('Inicio: 09:12'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Título'),
      'Cita dentista',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Nota (opcional)'),
      'Llevar radiografía y llegar 5 min antes',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.title.value, 'Cita dentista');
    expect(saved!.description.value, 'Llevar radiografía y llegar 5 min antes');
    final savedStart =
        DateTime.fromMillisecondsSinceEpoch(saved!.startAt.value, isUtc: true)
            .toLocal();
    expect(savedStart.hour, 9);
    expect(savedStart.minute, 12);
  });
}
