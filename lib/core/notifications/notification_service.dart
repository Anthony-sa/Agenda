import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../features/calendar/domain/recurrence_engine.dart';
import '../database/app_database.dart';

/// Recordatorio calculado listo para programarse en el sistema operativo.
class PlannedReminder {
  const PlannedReminder({
    required this.notificationId,
    required this.itemId,
    required this.title,
    required this.body,
    required this.fireAt,
  });

  final int notificationId;
  final String itemId;
  final String title;
  final String body;
  final DateTime fireAt;
}

class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  static bool _tzInitialized = false;

  static const _androidChannelId = 'agenda_reminders';
  static const _androidChannelName = 'Recordatorios de Agenda';
  static const _androidChannelDescription =
      'Avisos de eventos y tareas programados en Agenda';

  static const _windowsSettings = WindowsInitializationSettings(
    appName: 'Agenda',
    appUserModelId: 'com.personal.agenda.app',
    guid: '9d5c8f3e-4a2b-4c7d-9e1f-2a8b6c4d0e1a',
  );

  Future<void> init() async {
    if (_initialized) return;
    _ensureTimeZones();

    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        windows: _windowsSettings,
      );
      await _plugin.initialize(settings: settings);

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      }
      _initialized = true;
    } catch (e) {
      debugPrint('NotificationService.init omitido o no disponible: $e');
    }
  }

  static void _ensureTimeZones() {
    if (!_tzInitialized) {
      tz_data.initializeTimeZones();
      _tzInitialized = true;
    }
  }

  /// Calcula todos los recordatorios futuros dentro del horizonte [horizonDays]
  /// (expandiendo eventos recurrentes e ignorando tareas completadas o pasadas).
  static List<PlannedReminder> planUpcomingReminders(
    List<CalendarItem> items, {
    DateTime? now,
    int horizonDays = 30,
    int maxReminders = 50,
  }) {
    final referenceNow = now ?? DateTime.now();
    final rangeStart = referenceNow.subtract(const Duration(days: 1));
    final rangeEnd = referenceNow.add(Duration(days: horizonDays));

    final remindable = items
        .where(
          (i) =>
              i.deletedAt == null &&
              i.reminderMinutes != null &&
              !(i.type == 'task' && i.isCompleted),
        )
        .toList();

    if (remindable.isEmpty) return const [];

    final occurrences = CalendarRecurrenceEngine.expandItems(
      remindable,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
    );

    final planned = <PlannedReminder>[];
    for (final occ in occurrences) {
      final offsetMin = occ.item.reminderMinutes!;
      final fireAt = occ.start.subtract(Duration(minutes: offsetMin));
      if (!fireAt.isAfter(referenceNow)) continue;

      final timeStr = occ.isAllDay
          ? 'Todo el día'
          : DateFormat('HH:mm').format(occ.start);
      final prefix = occ.isTask ? 'Tarea' : 'Evento';
      final noteSnippet = occ.item.description.isNotEmpty
          ? ' · ${occ.item.description}'
          : '';
      final body = '$prefix ($timeStr)$noteSnippet';

      // ID entero positivo determinista a partir de itemId + timestamp de ocurrencia.
      final hash = Object.hash(occ.item.id, occ.start.millisecondsSinceEpoch) &
          0x7FFFFFFF;

      planned.add(
        PlannedReminder(
          notificationId: hash == 0 ? 1 : hash,
          itemId: occ.item.id,
          title: occ.item.title,
          body: body,
          fireAt: fireAt,
        ),
      );
    }

    planned.sort((a, b) => a.fireAt.compareTo(b.fireAt));
    if (planned.length > maxReminders) {
      return planned.sublist(0, maxReminders);
    }
    return planned;
  }

  /// Reprograma todas las notificaciones locales futuras a partir de la BD actual.
  Future<void> rescheduleAll(List<CalendarItem> items) async {
    if (!_initialized) {
      await init();
    }
    if (!_initialized) return;

    _ensureTimeZones();
    final upcoming = planUpcomingReminders(items);

    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('Error limpiando notificaciones previas: $e');
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _androidChannelId,
        _androidChannelName,
        channelDescription: _androidChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      windows: WindowsNotificationDetails(),
    );

    for (final reminder in upcoming) {
      try {
        final scheduledTz = tz.TZDateTime.from(
          reminder.fireAt.toUtc(),
          tz.UTC,
        );
        await _plugin.zonedSchedule(
          id: reminder.notificationId,
          title: reminder.title,
          body: reminder.body,
          scheduledDate: scheduledTz,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: reminder.itemId,
        );
      } catch (e) {
        debugPrint(
          'No se pudo programar notificación ${reminder.notificationId}: $e',
        );
      }
    }
  }

  /// Muestra una notificación inmediata para comprobar permisos/funcionamiento.
  Future<void> showTestNotification() async {
    if (!_initialized) {
      await init();
    }
    if (!_initialized) return;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _androidChannelId,
        _androidChannelName,
        channelDescription: _androidChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      windows: WindowsNotificationDetails(),
    );

    await _plugin.show(
      id: 999999,
      title: 'Agenda — Aviso de prueba',
      body: 'Las notificaciones locales están activas en este dispositivo.',
      notificationDetails: details,
    );
  }
}

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});
