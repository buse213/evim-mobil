import 'package:material_ui/material_ui.dart';

import 'add_bill_screen.dart';
import 'api.dart';
import 'bills.dart';
import 'expenses.dart';
import 'live.dart';
import 'receipts.dart' show formatDate, formatKurus, parseKurus;
import 'reminders.dart';

class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key, required this.home});

  final Home home;

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  late final LiveConnection _live;
  List<Bill>? _bills;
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
      final bills = await api.bills(widget.home.id);
      syncReminders();
      if (!mounted || load != _lastLoad) return;
      setState(() {
        _bills = bills;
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

  // bill verilirse düzenleme ekranı açılır.
  Future<void> _open([Bill? bill]) async {
    final DebtSummary debts; // Evdeki kişilerin listesi buradan geliyor.
    try {
      debts = await api.debts(widget.home.id);
    } catch (e) {
      if (mounted) _message(errorText(e));
      return;
    }
    if (!mounted) return;
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) =>
            AddBillScreen(home: widget.home, debts: debts, bill: bill),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _pay(Bill bill) async {
    final known = bill.amountKurus;
    var text = known == null ? '' : formatKurus(known).replaceAll(' TL', '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${bill.title} ödendi mi?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masraflara senin ödemen olarak eklenir.\n'
              'Bölüşen: ${bill.sharedText}\n'
              'Uygulama para göndermez.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: text,
              autofocus: known == null,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Tutar',
                suffixText: 'TL',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) => text = value,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ödedim'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final amount = parseKurus(text);
    if (amount == null || amount == 0) {
      _message('Tutarı 450 ya da 449,90 gibi yaz');
      return;
    }
    try {
      await api.payBill(widget.home.id, bill, amount);
      if (mounted) _message('${bill.title} masraflara eklendi');
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
    if (mounted) await _load();
  }

  Future<void> _delete(Bill bill) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ödeme silinsin mi?'),
        content: Text(
          '${bill.title} artık hatırlatılmayacak. '
          'Eski masraflar listede kalır.',
        ),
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
      await api.deleteBill(widget.home.id, bill.id);
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
    if (mounted) await _load();
  }

  Widget _card(Bill bill) {
    final colors = Theme.of(context).colorScheme;
    final amount = bill.amountKurus;
    final days = bill.daysLeft;
    final status = switch (days) {
      < 0 => '${-days} gün gecikti',
      0 => 'Bugün son gün',
      _ => '$days gün kaldı',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ListTile(
              leading: Icon(bill.category.icon),
              title: Text(bill.title),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${amount == null ? 'Tutar değişiyor' : formatKurus(amount)}'
                    ' • ${bill.periodMonths == 12 ? 'Her yıl' : 'Her ay'}',
                  ),
                  Text('Bölüşen: ${bill.sharedText}'),
                  Text(
                    '$status (${formatDate(bill.nextDue)})',
                    style: TextStyle(
                      color: days <= 3 ? colors.error : colors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              onTap: bill.isMine ? () => _open(bill) : null,
              trailing: bill.isMine
                  ? IconButton(
                      tooltip: 'Sil',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(bill),
                    )
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: FilledButton.tonal(
                onPressed: () => _pay(bill),
                child: const Text('Ödedim'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final bills = _bills;
    if (bills == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (_error != null) Text('$_error. Yenilemek için aşağı çek.'),
          if (bills != null && bills.isEmpty)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Text(
                'Henüz düzenli ödeme yok',
                textAlign: TextAlign.center,
              ),
            ),
          for (final bill in bills ?? <Bill>[]) _card(bill),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Düzenli ödemeler')),
      body: _body(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _open,
        icon: const Icon(Icons.add),
        label: const Text('Ödeme ekle'),
      ),
    );
  }
}