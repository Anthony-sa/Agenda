import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/database/database_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/section_background.dart';
import 'core/theme/theme_provider.dart';
import 'features/calendar/presentation/calendar_screen.dart';
import 'features/notes/presentation/notes_screen.dart';
import 'features/wheel/presentation/wheel_screen.dart';

class NavigationIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) => state = index;
}

final navigationIndexProvider =
    NotifierProvider<NavigationIndexNotifier, int>(
  NavigationIndexNotifier.new,
);

class AgendaApp extends ConsumerWidget {
  const AgendaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Agenda',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      locale: const Locale('es', 'ES'),
      supportedLocales: const [
        Locale('es', 'ES'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const HomeShell(),
    );
  }
}

class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  static const _screens = <Widget>[
    CalendarScreen(),
    NotesScreen(),
    WheelScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIndex = ref.watch(navigationIndexProvider);
    final currentSection = AppSection.values[selectedIndex];
    final backgroundConfig = ref.watch(sectionBackgroundProvider(currentSection));
    final themeMode = ref.watch(themeModeProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;

        final body = SectionBackground(
          config: backgroundConfig,
          child: IndexedStack(
            index: selectedIndex,
            children: _screens,
          ),
        );

        final themeIcon = switch (themeMode) {
          ThemeMode.system => Icons.brightness_auto_outlined,
          ThemeMode.light => Icons.light_mode_outlined,
          ThemeMode.dark => Icons.dark_mode_outlined,
        };

        final themeTooltip = switch (themeMode) {
          ThemeMode.system => 'Tema: Automático (sistema)',
          ThemeMode.light => 'Tema: Claro',
          ThemeMode.dark => 'Tema: Oscuro',
        };

        void showPendingFeature(String featureName) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('$featureName se implementará en los próximos días del roadmap.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
        }

        if (isWide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: (index) =>
                      ref.read(navigationIndexProvider.notifier).select(index),
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Tooltip(
                      message: 'Agenda',
                      child: CircleAvatar(
                        backgroundColor:
                            Theme.of(context).colorScheme.primaryContainer,
                        child: Icon(
                          Icons.event_note,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                  destinations: [
                    for (final section in AppSection.values)
                      NavigationRailDestination(
                        icon: Icon(section.icon),
                        selectedIcon: Icon(section.selectedIcon),
                        label: Text(section.label),
                      ),
                  ],
                  trailing: Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Apariencia y fondos',
                              icon: const Icon(Icons.wallpaper_outlined),
                              onPressed: () =>
                                  showPendingFeature('Apariencia y fondos'),
                            ),
                            IconButton(
                              tooltip: 'Sincronizar por Wi-Fi',
                              icon: const Icon(Icons.sync_outlined),
                              onPressed: () =>
                                  showPendingFeature('Sincronización local Wi-Fi'),
                            ),
                            IconButton(
                              tooltip: themeTooltip,
                              icon: Icon(themeIcon),
                              onPressed: () => ref
                                  .read(themeModeProvider.notifier)
                                  .cycleThemeMode(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const VerticalDivider(width: 1, thickness: 1),
                Expanded(
                  child: Scaffold(
                    backgroundColor: Colors.transparent,
                    appBar: AppBar(
                      title: Text(currentSection.label),
                    ),
                    body: body,
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(currentSection.label),
            actions: [
              IconButton(
                tooltip: 'Apariencia y fondos',
                icon: const Icon(Icons.wallpaper_outlined),
                onPressed: () => showPendingFeature('Apariencia y fondos'),
              ),
              IconButton(
                tooltip: 'Sincronizar por Wi-Fi',
                icon: const Icon(Icons.sync_outlined),
                onPressed: () =>
                    showPendingFeature('Sincronización local Wi-Fi'),
              ),
              IconButton(
                tooltip: themeTooltip,
                icon: Icon(themeIcon),
                onPressed: () =>
                    ref.read(themeModeProvider.notifier).cycleThemeMode(),
              ),
            ],
          ),
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: (index) =>
                ref.read(navigationIndexProvider.notifier).select(index),
            destinations: [
              for (final section in AppSection.values)
                NavigationDestination(
                  icon: Icon(section.icon),
                  selectedIcon: Icon(section.selectedIcon),
                  label: section.label,
                ),
            ],
          ),
        );
      },
    );
  }
}
