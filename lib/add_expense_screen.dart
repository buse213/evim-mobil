import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'expenses.dart';
import 'receipts.dart' show formatDate, formatKurus, parseKurus;

// Düzenlerken tutar kutusuna "1.234,50" yazılır.
String? _amountText(int? kurus) =>
    kurus == null ? null : formatKurus(kurus).replaceAll(' TL', '');

// "Market: süt, ekmek, peynir" (en fazla 100 harf).
String? _shoppingTitle(List<Item>? items) {
  if (items == null) return null;
  final title = 'Market: ${items.map((item) => item.name).join(', ')}';
  return title.length <= 100 ? title : '${title.substring(0, 97)}...';
}

class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({
    super.key,
    required this.home,
    required this.debts,
    this.expense,
    this.shoppingItems,
  });

  final Home home;
  final DebtSummary debts;
  final Expense? expense; // Verilirse düzenleme ekranı olur.
  final List<Item>? shoppingItems; // Alışveriş listesinde alınanlar.

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  late final Expense? _old = widget.expense;
  late final _title = TextEditingController(
    text: _old?.title ?? _shoppingTitle(widget.shoppingItems),
  );
  late final _amount = TextEditingController(
    text: _amountText(_old?.amountKurus),
  );

  late String _category =
      _old?.category.id ??
      (widget.shoppingItems == null ? categories.first.id : 'market');
  late DateTime _date = _old?.spentOn ?? DateTime.now();
  bool _saving = false;
  String? _error;

  // Yeni masrafta varsayılan: ben ödedim, herkes bölüşüyor.
  late String _paidBy = _old?.paidById ?? widget.debts.me;
  late final Set<String> _participants = {
    ...?_old?.participantIds,
    if (_old == null)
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
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final amount = parseKurus(_amount.text);
    if (amount == null || amount == 0) {
      setState(() => _error = 'Tutarı 600 ya da 599,90 gibi yaz');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await api.saveExpense(
        widget.home.id,
        expenseId: _old?.id,
        shoppingItems: widget.shoppingItems?.map((item) => item.id).toList(),
        title: _title.text,
        category: _category,
        amountKurus: amount,
        spentOn: _date,
        paidBy: _paidBy,
        participants: _participants.toList(),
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

  // "Kişi başı 200,00 TL"
  Widget _perPerson() {
    final amount = parseKurus(_amount.text);
    if (amount == null || amount == 0 || _participants.isEmpty) {
      return const SizedBox.shrink();
    }
    final share = amount ~/ _participants.length;
    final exact = amount % _participants.length == 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        '${_participants.length} kişi, kişi başı '
        '${exact ? '' : 'yaklaşık '}${formatKurus(share)}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final people = widget.debts.balances;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _old != null
              ? 'Masrafı düzenle'
              : widget.shoppingItems != null
              ? 'Alışverişi masrafa ekle'
              : 'Masraf ekle',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Ne için?',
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
                labelText: 'Tutar',
                suffixText: 'TL',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            _section('Kategori', [
              for (final category in categories)
                ChoiceChip(
                  label: Text(category.label),
                  selected: _category == category.id,
                  onSelected: (_) => setState(() => _category = category.id),
                ),
            ]),
            _section('Kim ödedi?', [
              for (final person in people)
                ChoiceChip(
                  label: Text(person.name),
                  selected: _paidBy == person.userId,
                  onSelected: (_) => setState(() => _paidBy = person.userId),
                ),
            ]),
            _section('Kimler bölüşüyor?', [
              for (final person in people)
                FilterChip(
                  label: Text(person.name),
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
            _perPerson(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today),
              title: const Text('Tarih'),
              subtitle: Text(formatDate(_date)),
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