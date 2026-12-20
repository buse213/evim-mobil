import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';
import 'live.dart';
import 'network.dart';
import 'reminders.dart';

// Evleri canlı izler, ağa tanınmayan yeni bir cihaz girince bildirim gösterir.
class NetworkAlerts {
  NetworkAlerts(List<Home> homes) {
    for (final home in homes) {
      _connections.add(LiveConnection(home.id, () => _check(home)));
    }
  }

  static const _storage = FlutterSecureStorage();

  final _connections = <LiveConnection>[];
  Future<void> _queue = Future.value();
  bool _closed = false;

  void close() {
    _closed = true;
    for (final connection in _connections) {
      connection.close();
    }
  }

  // Kontroller sırayla yapılır, yoksa aynı cihaz iki kez bildirilebilir.
  void _check(Home home) {
    _queue = _queue.then((_) => _checkNow(home));
  }

  Future<void> _checkNow(Home home) async {
    if (_closed) return;
    try {
      final network = await api.network(home.id);
      if (_closed || network.lastReport == null) return;

      final key = 'seen_${home.id}';
      final saved = await _storage.read(key: key);
      final current = [for (final device in network.devices) device.mac];
      if (saved != null) {
        final seen = (jsonDecode(saved) as List<dynamic>).cast<String>();
        final fresh = [
          for (final device in network.devices)
            if (!device.known && !seen.contains(device.mac)) device.title,
        ];
        if (fresh.isNotEmpty) {
          await showNetworkAlert('${home.name}: ${fresh.join(', ')}');
        }
      }
      // İlk taramada herkes "yeni" olurdu, o yüzden sadece kaydedilir.
      await _storage.write(key: key, value: jsonEncode(current));
    } catch (_) {
      // Sunucuya ulaşılamadı, sonraki değişiklikte yeniden bakılır.
    }
  }
}