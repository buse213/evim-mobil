import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'barcode_screen.dart';
import 'pantry.dart';
import 'receipts.dart' show formatDate;

class AddPantryScreen extends StatefulWidget {
  const AddPantryScreen({super.key, required this.home});

  final Home home;

  @override
  State<AddPantryScreen> createState() => _AddPantryScreenState();
}

class _AddPantryScreenState extends State<AddPantryScreen> {
  final _name = TextEditingController();

  String? _barcode;
  DateTime? _expiresOn;
  bool _busy = false;
  String? _info;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final barcode = await Navigator.of(
      context,
    ).push(MaterialPageRoute<String>(builder: (_) => const BarcodeScreen()));
    if (barcode == null || !mounted) return;

    setState(() {
      _barcode = barcode;
      _busy = true;
      _info = null;
      _error = null;
    });
    try {
      final name = await api.productName(widget.home.id, barcode);
      if (!mounted) return;
      setState(() {
        if (name != null) {
          _name.text = name;
          _info = 'Ürün tanındı';
        } else {
          _info = 'Yeni barkod. Adını yaz, bir dahaki sefere hatırlarım.';
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiresOn ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _expiresOn = picked);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await api.addPantryItem(
        widget.home.id,
        name: _name.text,
        barcode: _barcode,
        expiresOn: _expiresOn,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final expiresOn = _expiresOn;
    return Scaffold(
      appBar: AppBar(title: const Text('Dolaba ekle')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FilledButton.tonalIcon(
              onPressed: _busy ? null : _scan,
              icon: const Icon(Icons.qr_code_scanner),
              label: Text(_barcode == null ? 'Barkod okut' : 'Tekrar okut'),
            ),
            if (_barcode != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Barkod: $_barcode'),
              ),
            if (_info != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_info!),
              ),
            const SizedBox(height: 24),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Ürün',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: const Text('Son kullanma tarihi'),
              subtitle: Text(
                expiresOn == null ? 'Seçilmedi' : formatDate(expiresOn),
              ),
              trailing: expiresOn == null
                  ? const Icon(Icons.edit)
                  : IconButton(
                      tooltip: 'Tarihi kaldır',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _expiresOn = null),
                    ),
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
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Bekle...' : 'Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}