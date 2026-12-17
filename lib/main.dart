import 'package:material_ui/material_ui.dart';

import 'auth_screen.dart';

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
      home: const AuthScreen(),
    );
  }
}