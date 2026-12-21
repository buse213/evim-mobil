import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'chores.dart';
import 'receipts.dart' show formatDate;

class AddChoreScreen extends StatefulWidget {
  const AddChoreScreen({
    super.key,
    required this.home,
    required this.members,
    this.chore,
  });

  final Home home;
  final List<Member> members;
  final Chore? chore; // Verilirse düzenleme ekranı olur.

  @override
  State<AddChoreScreen> createState() => _AddChoreScreenState();
}

class _AddChoreScreenState extends State<AddChoreScreen> {
  static const _suggestions = ['Bulaşık', 'Çöp', 'Banyo', 'Süpürge', 'Çamaşır'];

  late final Chore? _old = widget.chore;
  late final _title = TextEditingController(text: _old?.title);
  late int _everyDays = _old?.everyDays ?? 7;
  late DateTime _nextDue = _old?.nextDue ?? DateTime.now();
  bool _saving = false;
  String? _error;

  // Yeni işte varsayılan: evdeki herkes sırada.
  late final Set<String> _rotation = {
    ...?_old?.rotationIds,
    if (_old == null)
      for (final member in widget.members) member.id,
  };

  // Eski işin sıklığı listede yoksa o da seçenek olur.
  List<int> get _frequencies => [
    ...choreFrequencies,
    if (!choreFrequencies.contains(_everyDays)) _everyDays,
  ];

  @override
  void dispose() {
    _title.dispose();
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
    if (_rotation.isEmpty) {
      setState(() => _error = 'En az bir kişi seç');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await api.saveChore(
        widget.home.id,
        choreId: _old?.id,
        title: _title.text,
        everyDays: _everyDays,
        rotation: _rotation.toList(),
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
        title: Text(_old == null ? 'İş ekle' : 'İşi düzenle'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'İş',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final text in _suggestions)
                  ActionChip(
                    label: Text(text),
                    onPressed: () => setState(() => _title.text = text),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _section('Ne sıklıkla?', [
              for (final days in _frequencies)
                ChoiceChip(
                  label: Text(everyText(days)),
                  selected: _everyDays == days,
                  onSelected: (_) => setState(() => _everyDays = days),
                ),
            ]),
            _section('Kimler sırayla yapacak?', [
              for (final member in widget.members)
                FilterChip(
                  label: Text(
                    member.isMe ? '${member.name} (sen)' : member.name,
                  ),
                  selected: _rotation.contains(member.id),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _rotation.add(member.id);
                    } else {
                      _rotation.remove(member.id);
                    }
                  }),
                ),
            ]),
            const Text(
              'Sıra, işi en uzun süredir yapmamış kişiye geçer. '
              'Başkasının sırasında yaparsan sayaca yazılır, sıra değişmez.',
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: const Text('Sıradaki gün'),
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