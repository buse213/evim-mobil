import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'api.dart';
import 'bills.dart';
import 'chores.dart';
import 'pantry.dart';
import 'receipts.dart';

const _maxReminders = 200; // Android'in alarm sınırının altında kalmak için.

const _warranty = NotificationDetails(
  android: AndroidNotificationDetails(
    'warranty',
    'Garanti hatırlatmaları',
    channelDescription: 'Garantisi bitmek üzere olan ürünler',
  ),
);

const _pantry = NotificationDetails(
  android: AndroidNotificationDetails(
    'pantry',
    'Dolap hatırlatmaları',
    channelDescription: 'Son kullanma tarihi yaklaşan ürünler',
  ),
);

const _bills = NotificationDetails(
  android: AndroidNotificationDetails(
    'bills',
    'Ödeme hatırlatmaları',
    channelDescription: 'Günü yaklaşan düzenli ödemeler',
  ),
);

const _chores = NotificationDetails(
  android: AndroidNotificationDetails(
    'chores',
    'Ev işi hatırlatmaları',
    channelDescription: 'Sırası sende olan ev işleri',
  ),
);

class _Reminder {
  _Reminder(this.time, this.title, this.body, this.details);

  final DateTime time;
  final String title;
  final String body;
  final NotificationDetails details;
}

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

// Verilen günden "days" gün önce, saat 10.00.
DateTime _before(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day - days, 10);

Future<List<_Reminder>> _collect() async {
  final reminders = <_Reminder>[];
  for (final home in await api.homes()) {
    for (final receipt in await api.receipts(home.id)) {
      final end = receipt.warrantyEnd;
      if (end == null) continue;
      for (final days in [30, 7]) {
        reminders.add(
          _Reminder(
            _before(end, days),
            'Garanti bitiyor',
            '${receipt.product} için $days gün kaldı',
            _warranty,
          ),
        );
      }
    }
    for (final item in await api.pantry(home.id)) {
      final date = item.expiresOn;
      if (date == null) continue;
      for (final days in [3, 1]) {
        reminders.add(
          _Reminder(
            _before(date, days),
            'Son kullanma tarihi yaklaşıyor',
            '${item.name} için $days gün kaldı',
            _pantry,
          ),
        );
      }
    }
    for (final bill in await api.bills(home.id)) {
      for (final days in [3, 0]) {
        reminders.add(
          _Reminder(
            _before(bill.nextDue, days),
            'Ödeme günü yaklaşıyor',
            days == 0
                ? '${bill.title} için bugün son gün'
                : '${bill.title} için $days gün kaldı',
            _bills,
          ),
        );
      }
    }
    for (final chore in await api.chores(home.id)) {
      if (!chore.isMyTurn) continue; // Sadece sıra bendeyse.
      reminders.add(
        _Reminder(
          _before(chore.nextDue, 0),
          'Sıra sende',
          '${chore.title} bugün senin sıranda',
          _chores,
        ),
      );
    }
  }
  final now = DateTime.now();
  reminders
    ..removeWhere((r) => !r.time.isAfter(now))
    ..sort((a, b) => a.time.compareTo(b.time));
  return reminders;
}

// Bütün evlere bakıp hatırlatmaları baştan kurar.
Future<void> syncReminders() async {
  final run = ++_lastRun;
  try {
    final reminders = await _collect();
    if (run != _lastRun) return; // Daha yeni bir eşitleme başladı.

    await (_ready ??= _prepare());
    await _plugin.cancelAllPendingNotifications();
    for (final (index, reminder) in reminders.take(_maxReminders).indexed) {
      if (run != _lastRun) return;
      await _plugin.zonedSchedule(
        id: index + 1,
        title: reminder.title,
        body: reminder.body,
        scheduledDate: tz.TZDateTime.from(reminder.time, tz.UTC),
        notificationDetails: reminder.details,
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
    notificationDetails: _warranty,
  );
  return (await _plugin.pendingNotificationRequests()).length;
}

const _network = NotificationDetails(
  android: AndroidNotificationDetails(
    'network',
    'Yeni cihaz uyarıları',
    channelDescription: "Ev Wi-Fi'ına bağlanan yeni cihazlar",
    importance: Importance.high,
    priority: Priority.high,
  ),
);

// Hemen bildirim gösterir. Numarası hatırlatmalarla (1-200) çakışmaz.
Future<void> showNetworkAlert(String body) async {
  await (_ready ??= _prepare());
  await _plugin.show(
    id: 1000,
    title: "Wi-Fi'ına yeni cihaz bağlandı",
    body: body,
    notificationDetails: _network,
  );
}