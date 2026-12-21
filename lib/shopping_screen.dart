import 'package:material_ui/material_ui.dart';

import 'add_expense_screen.dart';
import 'api.dart';
import 'expenses.dart';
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

  Future<void> _rename(Item item) async {
    var text = item.name;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ürünü düzelt'),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (value) => text = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _run(() => api.renameItem(widget.home.id, item.id, text));
    }
  }

  // Alınanları masraf olarak ekler. Kaydedilince listeden de kalkarlar.
  Future<void> _toExpense(List<Item> done) async {
    final DebtSummary debts; // Kim ödedi, kimler bölüşüyor seçimi için.
    try {
      debts = await api.debts(widget.home.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(errorText(e))));
      }
      return;
    }
    if (!mounted) return;
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => AddExpenseScreen(
          home: widget.home,
          debts: debts,
          shoppingItems: done,
        ),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _clearDone(int count) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Alınanlar kaldırılsın mı?'),
        content: Text('$count ürün listeden kalkacak, masraf eklenmeyecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Kaldır'),
          ),
        ],
      ),
    );
    if (ok == true) await _run(() => api.clearDoneItems(widget.home.id));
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
        secondary: IconButton(
          tooltip: 'Düzelt',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => _rename(item),
        ),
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

  // Alınan ürün varsa: masrafa ekle ya da sadece kaldır.
  Widget _doneBar() {
    final done = [
      for (final item in _items ?? <Item>[])
        if (item.done) item,
    ];
    if (done.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: () => _toExpense(done),
              icon: const Icon(Icons.payments),
              label: Text('${done.length} alınanı masrafa ekle'),
            ),
          ),
          TextButton(
            onPressed: () => _clearDone(done.length),
            child: const Text('Sadece kaldır'),
          ),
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
            _doneBar(),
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