import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

// Seçilen görünüm. Uygulama bunu dinler, değişince hemen yeniden çizilir.
final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);

const _storage = FlutterSecureStorage();
const _key = 'theme';

ThemeData buildTheme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: Colors.teal,
    brightness: brightness,
  ),
);

// Uygulama açılırken kayıtlı seçimi okur. Okunamazsa telefona göre kalır.
Future<void> loadTheme() async {
  try {
    final saved = await _storage.read(key: _key);
    themeMode.value = ThemeMode.values.firstWhere(
      (mode) => mode.name == saved,
      orElse: () => ThemeMode.system,
    );
  } catch (_) {}
}

Future<void> setTheme(ThemeMode mode) async {
  themeMode.value = mode;
  await _storage.write(key: _key, value: mode.name);
}