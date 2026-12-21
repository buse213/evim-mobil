import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'bills.dart';
import 'expenses.dart';
import 'receipts.dart' show formatDate, formatKurus, parseKurus;

// Düzenlerken tutar kutusuna "1.234,50" yazılır.
String? _amountText(int? kurus) =>
    kurus == null ? null : formatKurus(kurus).replaceAll(' TL', '');

class AddBillScreen extends StatefulWidget {
  const AddBillScreen({
    super.key,
    required this.home,
    required this.debts,
    this.bill,
  });

  final Home home;
  final DebtSummary debts;
  final Bill? bill; // Verilirse düzenleme ekranı olur.

  @override
  State<AddBillScreen> createState() => _AddBillScreenState();
}

class _AddBillScreenState extends State<AddBillScreen> {
  late final Bill? _old = widget.bill;
  late final _title = TextEditingController(text: _old?.title);
  late final _amount = TextEditingController(
    text: _amountText(_old?.amountKurus),
  );

  late String _category = _old?.category.id ?? 'fatura';
  late int _periodMonths = _old?.periodMonths ?? 1;
  late DateTime _nextDue = _old?.nextDue ?? DateTime.now();
  bool _saving = false;
  String? _error;

  // Seçim yoksa herkes bölüşüyor.
  late final Set<String> _participants = {
    ...?_old?.participantIds,
    if (_old?.participantIds.isEmpty ?? true)
      for (final person in widget.debts.balances) person.userId,
  };

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _nextDue,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _nextDue = picked);
  }

  Future<void> _save() async {
    final amountText = _amount.text.trim();
    final amount = parseKurus(amountText);
    if (amountText.isNotEmpty && (amount == null || amount == 0)) {
      setState(() => _error = 'Tutarı 450 ya da 449,90 gibi yaz');
      return;
    }
    if (_participants.isEmpty) {
      setState(() => _error = 'En az bir kişi seç');
      return;
    }
    final everyone = _participants.length == widget.debts.balances.length;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await api.saveBill(
        widget.home.id,
        billId: _old?.id,
        title: _title.text,
        category: _category,
        amountKurus: amount,
        periodMonths: _periodMonths,
        nextDue: _nextDue,
        // Boş liste "herkes" demek: eve sonradan katılanlar da dahil olur.
        participants: everyone ? [] : _participants.toList(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = errorText(e);
      });
    }
  }

  Widget _section(String title, List<Widget> chips) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: chips),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_old == null ? 'Düzenli ödeme ekle' : 'Ödemeyi düzenle'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Ödeme adı (İnternet, Kira...)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Tutar (her ay değişiyorsa boş bırak)',
                suffixText: 'TL',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            _section('Kimler bölüşüyor?', [
              for (final person in widget.debts.balances)
                FilterChip(
                  label: Text(
                    person.userId == widget.debts.me
                        ? '${person.name} (sen)'
                        : person.name,
                  ),
                  selected: _participants.contains(person.userId),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _participants.add(person.userId);
                    } else {
                      _participants.remove(person.userId);
                    }
                  }),
                ),
            ]),
            _section('Kategori', [
              for (final category in categories)
                ChoiceChip(
                  label: Text(category.label),
                  selected: _category == category.id,
                  onSelected: (_) => setState(() => _category = category.id),
                ),
            ]),
            _section('Ne sıklıkla?', [
              for (final option in const {1: 'Her ay', 12: 'Her yıl'}.entries)
                ChoiceChip(
                  label: Text(option.value),
                  selected: _periodMonths == option.key,
                  onSelected: (_) => setState(() => _periodMonths = option.key),
                ),
            ]),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: const Text('Sıradaki ödeme günü'),
              subtitle: Text(formatDate(_nextDue)),
              trailing: const Icon(Icons.edit),
              onTap: _pickDate,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Kaydediliyor...' : 'Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}