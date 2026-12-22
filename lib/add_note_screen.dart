import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'notes.dart';

class AddNoteScreen extends StatefulWidget {
  const AddNoteScreen({
    super.key,
    required this.home,
    required this.members,
    this.note,
  });

  final Home home;
  final List<Member> members;
  final Note? note; // Verilirse düzenleme ekranı olur.

  @override
  State<AddNoteScreen> createState() => _AddNoteScreenState();
}

class _AddNoteScreenState extends State<AddNoteScreen> {
  static const _suggestions = [
    'Wi-Fi',
    'Ev sahibi',
    'Kombi',
    'Ev kuralları',
    'Acil durum',
  ];

  late final Note? _old = widget.note;
  late final _title = TextEditingController(text: _old?.title);
  late final _body = TextEditingController(text: _old?.body);

  // Kimler görsün? Yeni notta evdeki herkes.
  late bool _everyone = !(_old?.isPrivate ?? false);
  late final Set<String> _selected = {
    ...?_old?.visibleTo,
    for (final member in widget.members)
      if (member.isMe) member.id, // Yazan her zaman görür.
  };
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await api.saveNote(
        widget.home.id,
        noteId: _old?.id,
        title: _title.text,
        body: _body.text,
        visibleTo: _everyone ? [] : _selected.toList(),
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
    return Scaffold(
      appBar: AppBar(title: Text(_old == null ? 'Not ekle' : 'Notu düzenle')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Başlık',
                border: OutlineInputBorder(),
              ),
            ),
            if (_old == null) ...[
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
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _body,
              minLines: 4,
              maxLines: 12,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Not',
                hintText: 'Ağ adı: EvAgi\nŞifre: ...',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Text('Kimler görsün?', style: Theme.of(context).textTheme.titleSmall),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Evdeki herkes'),
              subtitle: const Text('Sonradan eve katılanlar da görür'),
              value: _everyone,
              onChanged: (value) => setState(() => _everyone = value),
            ),
            if (!_everyone)
              Wrap(
                spacing: 8,
                children: [
                  for (final member in widget.members)
                    FilterChip(
                      label: Text(
                        member.isMe ? '${member.name} (sen)' : member.name,
                      ),
                      selected: _selected.contains(member.id),
                      // Kendini çıkaramazsın, yoksa notu göremezsin.
                      onSelected: member.isMe
                          ? null
                          : (selected) => setState(() {
                              if (selected) {
                                _selected.add(member.id);
                              } else {
                                _selected.remove(member.id);
                              }
                            }),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            Text(
              _everyone
                  ? 'Evdeki herkes bu notu görebilir ve düzenleyebilir.'
                  : 'Sadece seçtiklerin görebilir ve düzenleyebilir. '
                        'Diğerleri notun varlığını bile görmez.',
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