import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'auth_screen.dart';
import 'members_screen.dart';
import 'network_alerts.dart';
import 'profile_screen.dart';
import 'reminders.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.user});

  final User user;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late User _user = widget.user;
  NetworkAlerts? _alerts;
  List<Home>? _homes;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    syncReminders();
  }

  @override
  void dispose() {
    _alerts?.close();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final homes = await api.homes();
      if (!mounted) return;
      _alerts?.close();
      _alerts = NetworkAlerts(homes);
      setState(() {
        _homes = homes;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  // Kullanıcıdan bir yazı ister, sonra verilen işlemi yapıp listeyi yeniler.
  Future<void> _ask(
    String title,
    String label,
    Future<void> Function(String) action,
  ) async {
    var text = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          autofocus: true,
          decoration: InputDecoration(labelText: label),
          onChanged: (value) => text = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await action(text);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorText(e))));
    }
  }

  // Dönünce adını yeniden al, profilde değişmiş olabilir.
  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProfileScreen(user: _user)),
    );
    try {
      final user = await api.me();
      if (mounted) setState(() => _user = user);
    } catch (_) {
      // Hesap silindiyse ya da sunucu kapalıysa eski ad kalır.
    }
  }

  void _logout() {
    api.logout();
    clearReminders();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
    );
  }

  Widget _body() {
    final homes = _homes;
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('Tekrar dene')),
          ],
        ),
      );
    }
    if (homes == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (homes.isEmpty) {
      return const Center(child: Text('Henüz bir evin yok'));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final home in homes)
          Card(
            child: ListTile(
              leading: const Icon(Icons.home_rounded),
              title: Text(home.name),
              subtitle: Text(roleText(home.role)),
              trailing: const Icon(Icons.chevron_right),
              // Dönünce yenile: evden ayrılmış ya da ev sahibi olmuş olabilirsin.
              onTap: () => Navigator.of(context)
                  .push(
                    MaterialPageRoute<void>(
                      builder: (_) => MembersScreen(home: home),
                    ),
                  )
                  .then((_) => _load()),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Merhaba, ${_user.name}'),
        actions: [
          IconButton(
            tooltip: 'Profil',
            icon: const Icon(Icons.person),
            onPressed: _openProfile,
          ),
          IconButton(
            tooltip: 'Çıkış yap',
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: _body(),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () =>
                      _ask('Eve katıl', 'Davet kodu', api.joinHome),
                  child: const Text('Kodla katıl'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => _ask('Yeni ev', 'Ev adı', api.createHome),
                  child: const Text('Ev oluştur'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}