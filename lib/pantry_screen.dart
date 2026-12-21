import 'package:material_ui/material_ui.dart';

import 'add_pantry_screen.dart';
import 'api.dart';
import 'live.dart';
import 'pantry.dart';
import 'receipts.dart' show formatDate;
import 'reminders.dart';

class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key, required this.home});

  final Home home;

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  late final LiveConnection _live;
  List<PantryItem>? _items;
  String? _error;
  int _lastLoad = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _live = LiveConnection(widget.home.id, _load);
  }

  @override
  void dispose() {
    _live.close();
    super.dispose();
  }

  Future<void> _load() async {
    final load = ++_lastLoad;
    try {
      final items = await api.pantry(widget.home.id);
      syncReminders();
      if (!mounted || load != _lastLoad) return;
      setState(() {
        _items = items;
        _error = null;
      });
    } catch (e) {
      if (!mounted || load != _lastLoad) return;
      setState(() => _error = errorText(e));
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // item verilirse düzenleme ekranı açılır.
  Future<void> _open([PantryItem? item]) async {
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => AddPantryScreen(home: widget.home, item: item),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _finish(PantryItem item) async {
    final buy = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${item.name} bitti mi?'),
        content: const Text('Alışveriş listesine de ekleyebilirim.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Sadece çıkar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Listeye ekle'),
          ),
        ],
      ),
    );
    if (buy == null) return;

    try {
      await api.finishPantryItem(widget.home.id, item.id, buy: buy);
      if (!mounted) return;
      if (buy) _message('${item.name} alışveriş listesinde');
      await _load();
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
  }

  Widget _status(PantryItem item) {
    final colors = Theme.of(context).colorScheme;
    final days = item.daysLeft;
    final date = item.expiresOn;
    if (days == null || date == null) return const Text('Tarih girilmedi');

    final text = switch (days) {
      < 0 => 'Tarihi geçti',
      0 => 'Bugün son gün',
      _ => '$days gün kaldı',
    };
    return Text(
      '$text (${formatDate(date)})',
      style: TextStyle(
        color: days <= 3 ? colors.error : colors.primary,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _card(PantryItem item) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.kitchen),
        title: Text(item.name),
        subtitle: _status(item),
        onTap: () => _open(item),
        trailing: IconButton(
          tooltip: 'Bitti',
          icon: const Icon(Icons.check_circle_outline),
          onPressed: () => _finish(item),
        ),
      ),
    );
  }

  Widget _body() {
    final items = _items;
    if (items == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (_error != null) Text('$_error. Yenilemek için aşağı çek.'),
          if (items != null && items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Text('Dolap boş', textAlign: TextAlign.center),
            ),
          for (final item in items ?? <PantryItem>[]) _card(item),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dolapta ne var?')),
      body: _body(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _open,
        icon: const Icon(Icons.add),
        label: const Text('Ürün ekle'),
      ),
    );
  }
}