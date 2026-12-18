import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'live.dart';

class ShoppingScreen extends StatefulWidget {
  const ShoppingScreen({super.key, required this.home});

  final Home home;

  @override
  State<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends State<ShoppingScreen> {
  final _input = TextEditingController();
  late final LiveConnection _live;
  List<Item>? _items;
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
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // Üst üste yüklemelerde sadece en sonuncusunun cevabı kullanılır.
    final load = ++_lastLoad;
    try {
      final items = await api.items(widget.home.id);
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

  // İşlemi yapar, hata olursa gösterir, sonra listeyi yeniler.
  Future<bool> _run(Future<void> Function() action) async {
    var ok = true;
    try {
      await action();
    } catch (e) {
      ok = false;
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorText(e))));
      }
    }
    if (mounted) await _load();
    return ok;
  }

  Future<void> _add() async {
    final name = _input.text.trim();
    if (name.isEmpty) return;
    _input.clear();
    final ok = await _run(() => api.addItem(widget.home.id, name));
    if (!ok && mounted) _input.text = name;
  }

  void _delete(Item item) {
    setState(() => _items!.removeWhere((i) => i.id == item.id));
    _run(() => api.deleteItem(widget.home.id, item.id));
  }

  Widget _tile(Item item) {
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Theme.of(context).colorScheme.errorContainer,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete),
      ),
      onDismissed: (_) => _delete(item),
      child: CheckboxListTile(
        value: item.done,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(
          item.name,
          style: item.done
              ? const TextStyle(decoration: TextDecoration.lineThrough)
              : null,
        ),
        subtitle: Text('Ekleyen: ${item.addedBy}'),
        onChanged: (done) =>
            _run(() => api.setItemDone(widget.home.id, item.id, done ?? false)),
      ),
    );
  }

  Widget _list() {
    final items = _items;
    if (items == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('$_error. Yenilemek için aşağı çek.'),
            ),
          if (items != null && items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Text('Liste boş', textAlign: TextAlign.center),
            ),
          for (final item in items ?? <Item>[]) _tile(item),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alışveriş listesi')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _list()),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Ürün ekle',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _add(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton.filled(
                    tooltip: 'Ekle',
                    icon: const Icon(Icons.add),
                    onPressed: _add,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}