import 'package:material_ui/material_ui.dart';

import 'add_receipt_screen.dart';
import 'api.dart';
import 'live.dart';
import 'receipt_photo_screen.dart';
import 'receipts.dart';
import 'reminders.dart';

class ReceiptsScreen extends StatefulWidget {
  const ReceiptsScreen({super.key, required this.home});

  final Home home;

  @override
  State<ReceiptsScreen> createState() => _ReceiptsScreenState();
}

class _ReceiptsScreenState extends State<ReceiptsScreen> {
  late final LiveConnection _live;
  List<Receipt>? _receipts;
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
      final receipts = await api.receipts(widget.home.id);
      syncReminders();
      if (!mounted || load != _lastLoad) return;
      setState(() {
        _receipts = receipts;
        _error = null;
      });
    } catch (e) {
      if (!mounted || load != _lastLoad) return;
      setState(() => _error = errorText(e));
    }
  }

  Future<void> _delete(Receipt receipt) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Fiş silinsin mi?'),
        content: Text('${receipt.product} kalıcı olarak silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await api.deleteReceipt(widget.home.id, receipt.id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorText(e))));
    }
  }

  // receipt verilirse düzenleme ekranı açılır.
  Future<void> _open([Receipt? receipt]) async {
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => AddReceiptScreen(home: widget.home, receipt: receipt),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  void _openPhoto(Receipt receipt) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ReceiptPhotoScreen(home: widget.home, receipt: receipt),
      ),
    );
  }

  Future<void> _testReminder() async {
    final count = await testReminder();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$count hatırlatma kurulu')));
  }

  IconData _icon(Receipt receipt) {
    if (receipt.isPrivate) return Icons.lock;
    return receipt.hasPhoto ? Icons.image : Icons.receipt_long;
  }

  Widget _warranty(Receipt receipt) {
    final colors = Theme.of(context).colorScheme;
    final days = receipt.daysLeft;
    if (days == null) return const Text('Garanti yok');
    if (days < 0) {
      return Text('Garanti bitti', style: TextStyle(color: colors.outline));
    }
    return Text(
      days == 0 ? 'Garanti bugün bitiyor' : 'Garantiye $days gün kaldı',
      style: TextStyle(
        color: days <= 30 ? colors.error : colors.primary,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _card(Receipt receipt) {
    final amount = receipt.amountKurus;
    final details = [
      if (receipt.store.isNotEmpty) receipt.store,
      if (amount != null) formatKurus(amount),
      formatDate(receipt.purchaseDate),
    ].join(' • ');

    return Card(
      child: ListTile(
        leading: Icon(_icon(receipt)),
        title: Text(receipt.product),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(details),
            Text(
              receipt.isPrivate
                  ? 'Sadece sen görüyorsun'
                  : 'Ekleyen: ${receipt.addedBy}',
            ),
            _warranty(receipt),
            if (receipt.hasPhoto) const Text('Fotoğraf için dokun'),
          ],
        ),
        onTap: receipt.hasPhoto ? () => _openPhoto(receipt) : null,
        trailing: receipt.isMine
            ? PopupMenuButton<String>(
                tooltip: 'Seçenekler',
                onSelected: (choice) =>
                    choice == 'edit' ? _open(receipt) : _delete(receipt),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                  PopupMenuItem(value: 'delete', child: Text('Sil')),
                ],
              )
            : null,
      ),
    );
  }

  Widget _body() {
    final receipts = _receipts;
    if (receipts == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (_error != null) Text('$_error. Yenilemek için aşağı çek.'),
          if (receipts != null && receipts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Text('Henüz fiş yok', textAlign: TextAlign.center),
            ),
          for (final receipt in receipts ?? <Receipt>[]) _card(receipt),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fişler ve garantiler'),
        actions: [
          IconButton(
            tooltip: 'Bildirimi dene',
            icon: const Icon(Icons.notifications_active),
            onPressed: _testReminder,
          ),
        ],
      ),
      body: _body(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _open,
        icon: const Icon(Icons.add),
        label: const Text('Fiş ekle'),
      ),
    );
  }
}