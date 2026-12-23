import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../domain/calendar_models.dart';
import '../domain/recurrence_engine.dart';

class CalendarViewModeNotifier extends Notifier<CalendarViewMode> {
  @override
  CalendarViewMode build() => CalendarViewMode.month;

  void setMode(CalendarViewMode mode) => state = mode;
}

final calendarViewModeProvider =
    NotifierProvider<CalendarViewModeNotifier, CalendarViewMode>(
  CalendarViewModeNotifier.new,
);

class SelectedDateNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => CalendarDateUtils.dateOnly(DateTime.now());

  void selectDate(DateTime date) {
    state = CalendarDateUtils.dateOnly(date);
  }

  void goToToday() {
    state = CalendarDateUtils.dateOnly(DateTime.now());
  }

  void nextPeriod(CalendarViewMode mode) {
    state = switch (mode) {
      CalendarViewMode.month =>
        CalendarDateUtils.addMonthsClamped(state, 1),
      CalendarViewMode.week => state.add(const Duration(days: 7)),
      CalendarViewMode.day => state.add(const Duration(days: 1)),
    };
  }

  void previousPeriod(CalendarViewMode mode) {
    state = switch (mode) {
      CalendarViewMode.month =>
        CalendarDateUtils.addMonthsClamped(state, -1),
      CalendarViewMode.week => state.subtract(const Duration(days: 7)),
      CalendarViewMode.day => state.subtract(const Duration(days: 1)),
    };
  }
}

final selectedDateProvider = NotifierProvider<SelectedDateNotifier, DateTime>(
  SelectedDateNotifier.new,
);

final calendarItemsStreamProvider = StreamProvider<List<CalendarItem>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchActiveCalendarItems();
});

final weeklyScheduleBlocksProvider =
    StreamProvider<List<WeeklyScheduleBlock>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchActiveWeeklyBlocks();
});

final calendarStyleSettingsProvider =
    StreamProvider<CalendarStyleSetting?>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchCalendarStyleSettings();
});

final calendarDayBackgroundsProvider =
    StreamProvider<Map<String, CalendarDayBackground>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchActiveCalendarDayBackgrounds().map(
        (list) => {for (final bg in list) bg.dateKey: bg},
      );
});

/// Directorio local donde se almacenan las miniaturas de celdas del calendario.
final cellMediaDirProvider = FutureProvider<String?>((ref) async {
  try {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'agenda_media', 'cell_thumbs'));
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir.path;
  } catch (_) {
    // En entornos de test sin canal path_provider devolvemos null sin fallar.
    return null;
  }
});

/// Resuelve el archivo de imagen de una celda desde [mediaId].
File? resolveCellBackgroundFile(String mediaId, String? cellMediaDir) {
  if (mediaId.isEmpty) return null;
  final direct = File(mediaId);
  if (direct.existsSync()) return direct;
  if (cellMediaDir != null) {
    for (final ext in const ['jpg', 'jpeg', 'png', 'webp']) {
      final candidate = File(p.join(cellMediaDir, '$mediaId.$ext'));
      if (candidate.existsSync()) return candidate;
    }
    final exact = File(p.join(cellMediaDir, mediaId));
    if (exact.existsSync()) return exact;
  }
  return null;
}
