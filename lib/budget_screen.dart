import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'expenses.dart';
import 'receipts.dart' show formatKurus, parseKurus;

// Kategori başına aylık sınır. Evin ortak bütçesi, herkes değiştirebilir.
class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key, required this.home, required this.budgets});

  final Home home;
  final Map<String, int> budgets;

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  late final Map<String, TextEditingController> _amounts = {
    for (final category in categories)
      category.id: TextEditingController(
        text: widget.budgets[category.id] == null
            ? null
            : formatKurus(widget.budgets[category.id]!).replaceAll(' TL', ''),
      ),
  };
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in _amounts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final budgets = <String, int>{};
    for (final category in categories) {
      final text = _amounts[category.id]!.text.trim();
      if (text.isEmpty) continue; // Boş: bu kategoride sınır yok.
      final kurus = parseKurus(text);
      if (kurus == null || kurus <= 0) {
        setState(() => _error = '${category.label} için geçerli bir tutar gir');
        return;
      }
      budgets[category.id] = kurus;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await api.saveBudgets(widget.home.id, budgets);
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
    return Scaffold(
      appBar: AppBar(title: const Text('Aylık bütçe')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Her kategori için evin bir ayda harcamak istediği en fazla '
              'tutarı yaz. Sınır istemediğin kategoriyi boş bırak.',
            ),
            const SizedBox(height: 16),
            for (final category in categories) ...[
              TextField(
                controller: _amounts[category.id],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: category.label,
                  prefixIcon: Icon(category.icon),
                  suffixText: 'TL',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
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