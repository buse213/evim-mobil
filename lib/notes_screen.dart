import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'add_note_screen.dart';
import 'api.dart';
import 'live.dart';
import 'notes.dart';
import 'receipts.dart' show formatDate;

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key, required this.home});

  final Home home;

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  late final LiveConnection _live;
  List<Note>? _notes;
  String? _error;
  int _lastLoad = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _live = LiveConnection(widget.home.id, _load);
  }

  @override
  void dispose() {
    _live.close();
    super.dispose();
  }

  Future<void> _load() async {
    final load = ++_lastLoad;
    try {
      final notes = await api.notes(widget.home.id);
      if (!mounted || load != _lastLoad) return;
      setState(() {
        _notes = notes;
        _error = null;
      });
    } catch (e) {
      if (!mounted || load != _lastLoad) return;
      setState(() => _error = errorText(e));
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // note verilirse düzenleme ekranı açılır.
  Future<void> _open([Note? note]) async {
    final List<Member> members; // "Kimler görsün?" seçimi için.
    try {
      members = await api.members(widget.home.id);
    } catch (e) {
      if (mounted) _message(errorText(e));
      return;
    }
    if (!mounted) return;
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) =>
            AddNoteScreen(home: widget.home, members: members, note: note),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _copy(Note note) async {
    await Clipboard.setData(ClipboardData(text: note.body));
    if (mounted) _message('${note.title} kopyalandı');
  }

  Future<void> _delete(Note note) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Not silinsin mi?'),
        content: Text('${note.title} evdeki herkes için silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await api.deleteNote(widget.home.id, note.id);
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
    if (mounted) await _load();
  }

  Widget _card(Note note) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (note.isPrivate)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: Icon(Icons.lock, size: 18),
                  ),
                Expanded(
                  child: Text(
                    note.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Kopyala',
                  icon: const Icon(Icons.copy),
                  onPressed: () => _copy(note),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Seçenekler',
                  onSelected: (choice) =>
                      choice == 'edit' ? _open(note) : _delete(note),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                    PopupMenuItem(value: 'delete', child: Text('Sil')),
                  ],
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SelectableText(note.body),
            ),
            const SizedBox(height: 8),
            if (note.isPrivate)
              Text(
                'Sadece: ${note.visibleNames.join(', ')}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            Text(
              'Son düzenleyen: ${note.updatedBy} (${formatDate(note.updatedAt)})',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final notes = _notes;
    if (notes == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (_error != null) Text('$_error. Yenilemek için aşağı çek.'),
          if (notes != null && notes.isEmpty)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Text(
                'Pano boş. Wi-Fi şifresi, ev sahibinin numarası gibi '
                'herkesin bilmesi gerekenleri buraya yaz.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final note in notes ?? <Note>[]) _card(note),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ev panosu')),
      body: _body(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _open,
        icon: const Icon(Icons.add),
        label: const Text('Not ekle'),
      ),
    );
  }
}