import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'receipts.dart';

class AddReceiptScreen extends StatefulWidget {
  const AddReceiptScreen({super.key, required this.home});

  final Home home;

  @override
  State<AddReceiptScreen> createState() => _AddReceiptScreenState();
}

class _AddReceiptScreenState extends State<AddReceiptScreen> {
  static const _warrantyOptions = {
    0: 'Yok',
    6: '6 ay',
    12: '1 yıl',
    24: '2 yıl',
    36: '3 yıl',
    60: '5 yıl',
  };

  final _product = TextEditingController();
  final _store = TextEditingController();
  final _amount = TextEditingController();

  DateTime _date = DateTime.now();
  int _warrantyMonths = 24;
  bool _isPrivate = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _product.dispose();
    _store.dispose();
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
    final amountText = _amount.text.trim();
    final amount = parseKurus(amountText);
    if (amountText.isNotEmpty && amount == null) {
      setState(() => _error = 'Tutarı 1299,90 gibi yaz');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await api.addReceipt(
        widget.home.id,
        product: _product.text,
        store: _store.text,
        amountKurus: amount,
        purchaseDate: _date,
        warrantyMonths: _warrantyMonths,
        isPrivate: _isPrivate,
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

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    String? suffix,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: label,
          suffixText: suffix,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fiş ekle')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _field(_product, 'Ürün'),
            _field(_store, 'Mağaza (isteğe bağlı)'),
            _field(
              _amount,
              'Tutar (isteğe bağlı)',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              suffix: 'TL',
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today),
              title: const Text('Alış tarihi'),
              subtitle: Text(formatDate(_date)),
              trailing: const Icon(Icons.edit),
              onTap: _pickDate,
            ),
            const SizedBox(height: 8),
            const Text('Garanti süresi'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final option in _warrantyOptions.entries)
                  ChoiceChip(
                    label: Text(option.value),
                    selected: _warrantyMonths == option.key,
                    onSelected: (_) =>
                        setState(() => _warrantyMonths = option.key),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sadece ben göreyim'),
              subtitle: const Text('Kapalıysa evdeki herkes görür'),
              value: _isPrivate,
              onChanged: (value) => setState(() => _isPrivate = value),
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