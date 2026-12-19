import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'bills.dart';
import 'expenses.dart';
import 'receipts.dart' show formatDate, parseKurus;

class AddBillScreen extends StatefulWidget {
  const AddBillScreen({super.key, required this.home});

  final Home home;

  @override
  State<AddBillScreen> createState() => _AddBillScreenState();
}

class _AddBillScreenState extends State<AddBillScreen> {
  final _title = TextEditingController();
  final _amount = TextEditingController();

  String _category = 'fatura';
  int _periodMonths = 1;
  DateTime _nextDue = DateTime.now();
  bool _saving = false;
  String? _error;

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

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await api.addBill(
        widget.home.id,
        title: _title.text,
        category: _category,
        amountKurus: amount,
        periodMonths: _periodMonths,
        nextDue: _nextDue,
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

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleSmall;
    return Scaffold(
      appBar: AppBar(title: const Text('Düzenli ödeme ekle')),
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
            Text('Kategori', style: titleStyle),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final category in categories)
                  ChoiceChip(
                    label: Text(category.label),
                    selected: _category == category.id,
                    onSelected: (_) => setState(() => _category = category.id),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Ne sıklıkla?', style: titleStyle),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final option in const {1: 'Her ay', 12: 'Her yıl'}.entries)
                  ChoiceChip(
                    label: Text(option.value),
                    selected: _periodMonths == option.key,
                    onSelected: (_) =>
                        setState(() => _periodMonths = option.key),
                  ),
              ],
            ),
            const SizedBox(height: 8),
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