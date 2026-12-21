import 'package:material_ui/material_ui.dart';

import 'add_chore_screen.dart';
import 'api.dart';
import 'chores.dart';
import 'live.dart';
import 'receipts.dart' show formatDate;
import 'reminders.dart';

class ChoresScreen extends StatefulWidget {
  const ChoresScreen({super.key, required this.home});

  final Home home;

  @override
  State<ChoresScreen> createState() => _ChoresScreenState();
}

class _ChoresScreenState extends State<ChoresScreen> {
  late final LiveConnection _live;
  List<Chore>? _chores;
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
      final chores = await api.chores(widget.home.id);
      syncReminders();
      if (!mounted || load != _lastLoad) return;
      setState(() {
        _chores = chores;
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

  Future<bool> _confirm(String title, String text, String button) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(button),
          ),
        ],
      ),
    );
    return ok == true;
  }

  // chore verilirse düzenleme ekranı açılır.
  Future<void> _open([Chore? chore]) async {
    final List<Member> members; // Sıraya seçilecek kişiler.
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
            AddChoreScreen(home: widget.home, members: members, chore: chore),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _done(Chore chore) async {
    if (!chore.isMyTurn) {
      final ok = await _confirm(
        'Sen mi yaptın?',
        'Sıra: ${chore.turnName}. Sayaca senin adına yazılır, sıra değişmez.',
        'Yaptım',
      );
      if (!ok) return;
    }
    try {
      await api.doneChore(widget.home.id, chore.id);
      if (mounted) _message('Eline sağlık! 👏');
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
    if (mounted) await _load();
  }

  Future<void> _delete(Chore chore) async {
    final ok = await _confirm(
      'İş silinsin mi?',
      '${chore.title} ve sayaçları silinecek.',
      'Sil',
    );
    if (!ok) return;
    try {
      await api.deleteChore(widget.home.id, chore.id);
    } catch (e) {
      if (mounted) _message(errorText(e));
    }
    if (mounted) await _load();
  }

  Widget _card(Chore chore) {
    final colors = Theme.of(context).colorScheme;
    final days = chore.daysLeft;
    final status = switch (days) {
      < 0 => '${-days} gün gecikti',
      0 => 'Bugün',
      1 => 'Yarın',
      _ => '$days gün sonra',
    };
    final last = chore.lastDoneAt;
    return Card(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ListTile(
              leading: const Icon(Icons.cleaning_services),
              title: Text(chore.title),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chore.isMyTurn ? 'Sıra sende!' : 'Sıra: ${chore.turnName}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: chore.isMyTurn ? colors.primary : null,
                    ),
                  ),
                  Text(
                    '$status (${formatDate(chore.nextDue)}) • '
                    '${everyText(chore.everyDays)}',
                    style: TextStyle(color: days <= 0 ? colors.error : null),
                  ),
                  if (last != null)
                    Text('Son yapan: ${chore.lastDoneBy} (${formatDate(last)})'),
                  Text('Son 30 gün: ${chore.countsText}'),
                ],
              ),
              onTap: chore.canEdit ? () => _open(chore) : null,
              trailing: chore.canEdit
                  ? IconButton(
                      tooltip: 'Sil',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(chore),
                    )
                  : null,
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: chore.isMyTurn
                  ? FilledButton(
                      onPressed: () => _done(chore),
                      child: const Text('Yaptım'),
                    )
                  : FilledButton.tonal(
                      onPressed: () => _done(chore),
                      child: const Text('Yaptım'),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final chores = _chores;
    if (chores == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (_error != null) Text('$_error. Yenilemek için aşağı çek.'),
          if (chores != null && chores.isEmpty)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Text(
                'Henüz iş yok. Bulaşık, çöp gibi işleri ekle, '
                'sıra kendiliğinden dönsün.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final chore in chores ?? <Chore>[]) _card(chore),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ev işleri')),
      body: _body(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _open,
        icon: const Icon(Icons.add),
        label: const Text('İş ekle'),
      ),
    );
  }
}