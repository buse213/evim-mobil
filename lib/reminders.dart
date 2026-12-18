import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'api.dart';
import 'receipts.dart';

const _daysBefore = [30, 7];
const _maxReminders = 200; // Android'in alarm sınırının altında kalmak için.

const _details = NotificationDetails(
  android: AndroidNotificationDetails(
    'warranty',
    'Garanti hatırlatmaları',
    channelDescription: 'Garantisi bitmek üzere olan ürünler',
  ),
);

final _plugin = FlutterLocalNotificationsPlugin();
Future<void>? _ready;
int _lastRun = 0;

Future<void> _prepare() async {
  await _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
    ),
  );
  await _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.requestNotificationsPermission();
}

// Bütün evlerdeki garantilere bakıp hatırlatmaları baştan kurar.
Future<void> syncReminders() async {
  final run = ++_lastRun;
  try {
    final now = DateTime.now();
    final reminders = <({DateTime time, String body})>[];
    for (final home in await api.homes()) {
      for (final receipt in await api.receipts(home.id)) {
        final end = receipt.warrantyEnd;
        if (end == null) continue;
        for (final days in _daysBefore) {
          final time = DateTime(end.year, end.month, end.day - days, 10);
          if (time.isAfter(now)) {
            reminders.add((
              time: time,
              body: '${receipt.product} için $days gün kaldı',
            ));
          }
        }
      }
    }
    if (run != _lastRun) return; // Daha yeni bir eşitleme başladı.

    await (_ready ??= _prepare());
    await _plugin.cancelAllPendingNotifications();
    reminders.sort((a, b) => a.time.compareTo(b.time));
    for (final (index, reminder) in reminders.take(_maxReminders).indexed) {
      if (run != _lastRun) return;
      await _plugin.zonedSchedule(
        id: index + 1,
        title: 'Garanti bitiyor',
        body: reminder.body,
        scheduledDate: tz.TZDateTime.from(reminder.time, tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  } catch (_) {
    // Sunucu kapalıysa eski hatırlatmalar kalır, sonra yeniden denenir.
  }
}

// Çıkış yapınca bu hesabın hatırlatmaları telefonda kalmasın.
Future<void> clearReminders() async {
  _lastRun++;
  await (_ready ??= _prepare());
  await _plugin.cancelAllPendingNotifications();
}

// Deneme bildirimi gösterir, kurulu hatırlatma sayısını döndürür.
Future<int> testReminder() async {
  await (_ready ??= _prepare());
  await _plugin.show(
    id: 0,
    title: 'Garanti bitiyor',
    body: 'Bu bir deneme bildirimi',
    notificationDetails: _details,
  );
  return (await _plugin.pendingNotificationRequests()).length;
}