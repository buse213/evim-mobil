import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'auth_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Evim'),
        actions: [
          IconButton(
            tooltip: 'Çıkış yap',
            icon: const Icon(Icons.logout),
            onPressed: () {
              api.logout();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
              );
            },
          ),
        ],
      ),
      body: Center(
        child: Text(
          'Hoş geldin, ${user.name}!',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ),
    );
  }
}