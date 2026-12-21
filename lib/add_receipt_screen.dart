import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'receipt_scanner.dart';
import 'receipts.dart';

// Düzenlerken tutar kutusuna "1.234,50" yazılır.
String? _amountText(int? kurus) =>
    kurus == null ? null : formatKurus(kurus).replaceAll(' TL', '');

class AddReceiptScreen extends StatefulWidget {
  const AddReceiptScreen({super.key, required this.home, this.receipt});

  final Home home;
  final Receipt? receipt; // Verilirse düzenleme ekranı olur.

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

  late final Receipt? _old = widget.receipt;
  late final _product = TextEditingController(text: _old?.product);
  late final _store = TextEditingController(text: _old?.store);
  late final _amount = TextEditingController(
    text: _amountText(_old?.amountKurus),
  );

  late DateTime _date = _old?.purchaseDate ?? DateTime.now();
  late int _warrantyMonths = _old?.warrantyMonths ?? 24;
  late bool _isPrivate = _old?.isPrivate ?? false;
  bool _busy = false;
  XFile? _photo;
  late String? _info = (_old?.hasPhoto ?? false)
      ? 'Kayıtlı fotoğrafı var. Yenisini seçersen değişir.'
      : null;
  String? _error;

  // Eski fişin garantisi listede yoksa o da seçenek olur (ör. 18 ay).
  Map<int, String> get _options => {
    ..._warrantyOptions,
    if (!_warrantyOptions.containsKey(_warrantyMonths))
      _warrantyMonths: '$_warrantyMonths ay',
  };

  @override
  void dispose() {
    _product.dispose();
    _store.dispose();
    _amount.dispose();
    super.dispose();
  }

  // Fotoğrafı alır, okur ve formu doldurur. Son kontrol kullanıcıda.
  Future<void> _scan(ImageSource source) async {
    setState(() {
      _busy = true;
      _info = null;
      _error = null;
    });
    try {
      final photo = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 85,
      );
      if (photo == null || !mounted) return;
      setState(() => _photo = photo);

      final result = await scanReceipt(photo.path);
      if (!mounted) return;
      final store = result.store;
      final amount = result.amountKurus;
      final date = result.date;
      setState(() {
        if (store != null) _store.text = store;
        if (amount != null) {
          _amount.text = formatKurus(amount).replaceAll(' TL', '');
        }
        if (date != null) _date = date;
        final missing = [
          if (store == null) 'mağaza',
          if (amount == null) 'tutar',
          if (date == null) 'tarih',
        ];
        _info = missing.isEmpty
            ? 'Fiş okundu. Kaydetmeden önce bilgileri kontrol et.'
            : 'Okunamayan: ${missing.join(', ')}. Elle doldur, '
                  'diğerlerini de kontrol et.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Fiş okunamadı, bilgileri elle gir');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
      _busy = true;
      _error = null;
    });
    final String id;
    try {
      id = await api.saveReceipt(
        widget.home.id,
        receiptId: _old?.id,
        product: _product.text,
        store: _store.text,
        amountKurus: amount,
        purchaseDate: _date,
        warrantyMonths: _warrantyMonths,
        isPrivate: _isPrivate,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = errorText(e);
      });
      return;
    }

    // Fiş kaydedildi. Fotoğraf yüklenemezse fişi tekrar ekletme.
    final photo = _photo;
    if (photo != null) {
      try {
        await api.upload(
          '/homes/${widget.home.id}/receipts/$id/photo',
          await photo.readAsBytes(),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Fiş kaydedildi ama fotoğraf yüklenemedi: ${errorText(e)}',
            ),
          ),
        );
      }
    }
    if (mounted) Navigator.of(context).pop(true);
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

  Widget _photoSection() {
    final photo = _photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (photo != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(photo.path),
                height: 200,
                fit: BoxFit.cover,
              ),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: _busy ? null : () => _scan(ImageSource.camera),
                icon: const Icon(Icons.photo_camera),
                label: const Text('Fişi çek'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _scan(ImageSource.gallery),
                icon: const Icon(Icons.photo_library),
                label: const Text('Galeri'),
              ),
            ),
          ],
        ),
        if (_info != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_info!),
          ),
        const SizedBox(height: 24),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_old == null ? 'Fiş ekle' : 'Fişi düzenle'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _photoSection(),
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
                for (final option in _options.entries)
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
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Bekle...' : 'Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}