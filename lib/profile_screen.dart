import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'auth_screen.dart';
import 'reminders.dart';
import 'theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.user});

  final User user;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late User _user = widget.user;

  void _message(String text) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(text)));
  }

  // Alanları olan bir pencere açar. Vazgeçilirse null döner.
  Future<List<String>?> _form({
    required String title,
    required List<String> labels,
    required String button,
    bool obscure = false,
    String initial = '',
    String? note,
  }) {
    final values = List.generate(labels.length, (i) => i == 0 ? initial : '');
    return showDialog<List<String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (note != null) ...[Text(note), const SizedBox(height: 16)],
            for (final (i, label) in labels.indexed) ...[
              TextFormField(
                initialValue: values[i],
                autofocus: i == 0,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: label,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (value) => values[i] = value,
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(values),
            child: Text(button),
          ),
        ],
      ),
    );
  }

  Future<void> _editName() async {
    final result = await _form(
      title: 'Adını değiştir',
      labels: ['Ad'],
      button: 'Kaydet',
      initial: _user.name,
    );
    if (result == null) return;
    try {
      final user = await api.updateName(result[0]);
      if (mounted) setState(() => _user = user);
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
  }

  Future<void> _changePassword() async {
    final result = await _form(
      title: 'Şifreni değiştir',
      labels: ['Şu anki şifre', 'Yeni şifre (en az 8 karakter)'],
      button: 'Değiştir',
      obscure: true,
    );
    if (result == null) return;
    try {
      await api.changePassword(result[0], result[1]);
      if (mounted) {
        _message('Şifren değişti. Diğer telefonlardaki oturumların kapatıldı.');
      }
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
  }

  Future<void> _deleteAccount() async {
    final result = await _form(
      title: 'Hesabını sil',
      labels: ['Şifren'],
      button: 'Hesabı sil',
      obscure: true,
      note:
          'Bu geri alınamaz. Önce bütün evlerden ayrılmalısın. '
          'Eski masraflarda adın "Silinmiş hesap" olarak görünür.',
    );
    if (result == null) return;
    try {
      await api.deleteAccount(result[0]);
      await clearReminders();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
        (_) => false,
      );
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person),
                  title: Text(_user.name),
                  subtitle: const Text('Ad'),
                  trailing: const Icon(Icons.edit),
                  onTap: _editName,
                ),
                ListTile(
                  leading: const Icon(Icons.email),
                  title: Text(_user.email),
                  subtitle: const Text('E-posta'),
                ),
                ListTile(
                  leading: const Icon(Icons.lock),
                  title: const Text('Şifreni değiştir'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _changePassword,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Görünüm', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: themeMode,
            builder: (context, mode, _) => SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto),
                  label: Text('Telefona göre'),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode),
                  label: Text('Açık'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode),
                  label: Text('Koyu'),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (selection) => setTheme(selection.first),
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _deleteAccount,
            icon: Icon(Icons.delete_forever, color: colors.error),
            label: Text('Hesabı sil', style: TextStyle(color: colors.error)),
          ),
        ],
      ),
    );
  }
}