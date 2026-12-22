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
      final warning = await _budgetWarning(amount);
      if (!mounted) return;
      // Uygulamada tek bir mesaj kutusu var, bu ekran kapansa da uyarı
      // bir önceki ekranda görünmeye devam eder.
      if (warning != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('⚠️ $warning')));
      }
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = errorText(e);
      });
    }
  }

  // Bu masrafla kategorinin aylık bütçesi %80'i ya da sınırı geçtiyse
  // uyarı yazısı döner. Sunucudan güncel hâline bakar.
  Future<String?> _budgetWarning(int amount) async {
    try {
      final limit = (await api.budgets(widget.home.id))[_category];
      if (limit == null) return null;
      final expenses = await api.expenses(widget.home.id, month: _date);
      var spent = 0;
      for (final expense in expenses) {
        if (expense.category.id == _category) spent += expense.amountKurus;
      }
      // Masraftan önce ne kadardı? Düzenlemede eski tutar o aydaysa geri eklenir.
      var before = spent - amount;
      final old = _old;
      if (old != null &&
          old.category.id == _category &&
          old.spentOn.year == _date.year &&
          old.spentOn.month == _date.month) {
        before += old.amountKurus;
      }
      int level(int kurus) =>
          kurus >= limit ? 2 : (kurus * 10 >= limit * 8 ? 1 : 0);
      // Aşıldıysa her masrafta uyarır. %80 uyarısı sadece ilk geçişte çıkar.
      if (level(spent) < 2 && level(spent) <= level(before)) return null;

      final label = categoryOf(_category).label;
      return level(spent) == 2
          ? '$label bütçesi ${formatKurus(spent - limit)} aşıldı'
          : '$label bütçesinin %${spent * 100 ~/ limit}\'i doldu';
    } catch (_) {
      return null; // Masraf kaydedildi, uyarı olmasa da olur.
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