import 'package:agenda/app.dart';
import 'package:agenda/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
      'Navegación adaptativa en Windows (NavigationRail) entre las 3 secciones',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localBackgroundsStreamProvider
              .overrideWith((ref) => Stream.value(const [])),
        ],
        child: const AgendaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Sección Calendario'), findsOneWidget);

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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localBackgroundsStreamProvider
              .overrideWith((ref) => Stream.value(const [])),
        ],
        child: const AgendaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Sección Calendario'), findsOneWidget);

    await tester.tap(find.text('Notas'));
    await tester.pumpAndSettle();
    expect(find.text('Sección Notas'), findsOneWidget);

    await tester.tap(find.text('Ruleta'));
    await tester.pumpAndSettle();
    expect(find.text('Sección Aburrimiento (Ruleta)'), findsOneWidget);
  });
}
