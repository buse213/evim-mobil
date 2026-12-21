import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'auth_screen.dart';
import 'home_screen.dart';
import 'theme.dart';

Future<void> main() async {
  // Kayıtlı tema, ilk ekran çizilmeden okunur. Yoksa ekran bir an yanlış renkte açılır.
  WidgetsFlutterBinding.ensureInitialized();
  await loadTheme();
  runApp(const EvimApp());
}

class EvimApp extends StatelessWidget {
  const EvimApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (context, mode, _) => MaterialApp(
        title: 'Evim',
        debugShowCheckedModeBanner: false,
        // Takvim, saat seçici ve düğmeler Türkçe olsun.
        locale: const Locale('tr'),
        supportedLocales: const [Locale('tr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: mode,
        home: const StartScreen(),
      ),
    );
  }
}

// Kayıtlı oturum varsa evlere, yoksa giriş ekranına yönlendirir.
// Sunucuya ulaşılamazsa oturumu silmeden "Tekrar dene" gösterir.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  late Future<User?> _user = api.restore();

  // Sunucu kapalıyken hata anında döner. Kısa bekleme olmazsa
  // yükleme çemberi görünmez, buton çalışmıyor sanılır.
  void _retry() => setState(() {
    _user = Future.delayed(const Duration(milliseconds: 700), api.restore);
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<User?>(
      future: _user,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      errorText(snapshot.error!),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _retry,
                      child: const Text('Tekrar dene'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        final user = snapshot.data;
        return user == null ? const AuthScreen() : HomeScreen(user: user);
      },
    );
  }
}