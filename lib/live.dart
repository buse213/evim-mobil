import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// Sunucuya açık bir bağlantı tutar. Liste değişince onChange çağrılır.
// Bağlantı koparsa 3 saniyede bir yeniden dener.
class LiveConnection {
  LiveConnection(this.homeId, this.onChange) {
    _run();
  }

  final String homeId;
  final void Function() onChange;

  WebSocket? _socket;
  bool _closed = false;

  Future<void> _run() async {
    while (!_closed) {
      try {
        final token = await const FlutterSecureStorage().read(key: 'token');
        final socket = await WebSocket.connect(
          'ws://127.0.0.1:8080/homes/$homeId/live',
          headers: {'Authorization': 'Bearer $token'},
        ).timeout(const Duration(seconds: 10));
        if (_closed) {
          await socket.close();
          return;
        }

        socket.pingInterval = const Duration(seconds: 20);
        _socket = socket;
        onChange(); // Bağlantı yokken kaçan değişiklikleri al.
        await for (final _ in socket) {
          if (!_closed) onChange();
        }
      } catch (_) {
        // Sunucuya ulaşılamadı, aşağıda bekleyip yeniden denenecek.
      }
      if (!_closed) await Future<void>.delayed(const Duration(seconds: 3));
    }
  }

  void close() {
    _closed = true;
    _socket?.close();
  }
}