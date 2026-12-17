import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'auth_screen.dart';
import 'home_screen.dart';

void main() {
  runApp(const EvimApp());
}

class EvimApp extends StatelessWidget {
  const EvimApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Evim',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      home: const StartScreen(),
    );
  }
}

// Kayıtlı oturum varsa evlere, yoksa giriş ekranına yönlendirir.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  late final Future<User?> _user = api.restore();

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
        final user = snapshot.data;
        return user == null ? const AuthScreen() : HomeScreen(user: user);
      },
    );
  }
}